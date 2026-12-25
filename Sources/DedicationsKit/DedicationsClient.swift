import DedicationsDomain
import Foundation

/// A client app's access to its dedications: the cached content at once, and the server's when
/// refreshed. A failed refresh leaves the cached content as it was.
public actor DedicationsClient {
    private let applicationID: ApplicationID
    private let source: any PublishedContentSource
    private let cache: any DedicationsCache
    private let minimumRefreshInterval: Duration
    private let language: LanguageIdentifier?

    private var current: PublishedContent?
    private var didReadCache = false
    private var lastRefresh: ContinuousClock.Instant?
    private var refreshTask: Task<PublishedContent?, any Error>?
    private var observers: [UUID: AsyncStream<PublishedContent?>.Continuation] = [:]

    /// Creates a client that reads Cloud Firestore.
    public init(configuration: DedicationsConfiguration) {
        self.init(
            applicationID: configuration.applicationID,
            source: FirestoreRESTSource(configuration: configuration),
            cache: configuration.makeCache(),
            minimumRefreshInterval: configuration.minimumRefreshInterval,
            language: configuration.language
        )
    }

    /// Creates a client from replaceable parts, for tests, previews and other back ends.
    public init(
        applicationID: ApplicationID,
        source: any PublishedContentSource,
        cache: any DedicationsCache,
        minimumRefreshInterval: Duration = .seconds(900),
        language: LanguageIdentifier? = nil
    ) {
        self.applicationID = applicationID
        self.source = source
        self.cache = cache
        self.minimumRefreshInterval = minimumRefreshInterval
        self.language = language
    }

    /// What to show in `placement` at `date`, from the cached content and without the network.
    public func selection(
        for placement: DedicationPlacement,
        at date: Date = .now
    ) async -> DedicationSelection {
        guard let content = await content() else {
            return .empty
        }
        return DedicationsEngine.selection(
            from: content,
            placement: placement,
            language: language
                ?? Self.language(for: Locale.preferredLanguages, in: content.application),
            at: date
        )
    }

    /// The content as last fetched, without using the network. `nil` before the first
    /// successful refresh, and after the application was deactivated.
    public func content() async -> PublishedContent? {
        if !didReadCache {
            // A file that cannot be read counts as no cache, and the next refresh replaces it.
            let cached = try? await cache.cachedContent(applicationId: applicationID)
            if !didReadCache {
                current = cached
                didReadCache = true
            }
        }
        return current
    }

    /// Asks the server for changes and returns the content. Calls made while one is running
    /// share its result, and only what changed is downloaded.
    ///
    /// - Parameter force: Ask even if the last refresh was a short while ago.
    @discardableResult
    public func refresh(force: Bool = false) async throws -> PublishedContent? {
        if let refreshTask {
            return try await refreshTask.value
        }
        if !force, let lastRefresh, lastRefresh.duration(to: .now) < minimumRefreshInterval {
            return current
        }
        let task = Task { try await fetch() }
        refreshTask = task
        defer { refreshTask = nil }
        return try await task.value
    }

    /// The current content and then every change to it.
    public func updates() async -> AsyncStream<PublishedContent?> {
        _ = await content()
        let (stream, continuation) = AsyncStream.makeStream(
            of: PublishedContent?.self, bufferingPolicy: .bufferingNewest(1))
        let id = UUID()
        observers[id] = continuation
        continuation.onTermination = { _ in
            Task { await self.removeObserver(id) }
        }
        continuation.yield(current)
        return stream
    }

    /// The first of the reader's languages that the application supports, or its default.
    static func language(
        for preferred: [String],
        in application: PublishedApplication
    ) -> LanguageIdentifier {
        preferred.lazy
            .compactMap { try? LanguageIdentifier($0) }
            .first {
                LanguageFallback.language(
                    requested: $0, default: $0, available: application.supportedLanguages) != nil
            } ?? application.defaultLanguage
    }

    private func fetch() async throws -> PublishedContent? {
        let cached = await content()
        guard let application = try await source.application(applicationID) else {
            // If the file cannot be removed now, the next refresh tries again.
            try? await cache.removeContent(applicationId: applicationID)
            adopt(nil)
            return nil
        }
        let catalogRevision = try await source.catalogRevision()
        let applicationIsUnchanged = cached?.application.revision == application.revision
        let catalogIsUnchanged = cached?.catalogRevision == catalogRevision
        if let cached, applicationIsUnchanged, catalogIsUnchanged {
            adopt(cached)
            return cached
        }

        let dedications =
            if let cached, applicationIsUnchanged {
                cached.dedications
            } else {
                try await source.dedications(of: applicationID)
            }
        let types =
            if let cached, catalogIsUnchanged {
                cached.types
            } else {
                try await source.types()
            }
        let content = try PublishedContent(
            application: application,
            catalogRevision: catalogRevision,
            types: types,
            dedications: dedications
        )
        // Content that cannot be saved is still shown, and is fetched again at the next launch.
        try? await cache.store(content, applicationId: applicationID)
        adopt(content)
        return content
    }

    private func adopt(_ content: PublishedContent?) {
        lastRefresh = .now
        guard content != current else {
            return
        }
        current = content
        for observer in observers.values {
            observer.yield(content)
        }
    }

    private func removeObserver(_ id: UUID) {
        observers[id] = nil
    }
}
