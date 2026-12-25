import DedicationsDomain
import Foundation

/// Actor-backed applications repository for tests, previews, and local development.
public actor InMemoryApplicationsRepository: ApplicationsObserving {
    private var storage: [ApplicationID: ApplicationSummary]
    private var observers = ObserverRegistry<Bool, [ApplicationSummary]>()

    /// Creates a repository seeded with applications.
    public init(applications: [Application] = []) throws {
        var storage: [ApplicationID: ApplicationSummary] = [:]
        for application in applications {
            let summary = try ApplicationSummary(
                application: application,
                dedicationCount: 0
            )
            guard storage.updateValue(summary, forKey: application.id) == nil else {
                throw RepositoryError.conflict(
                    resource: .application,
                    id: application.id.value
                )
            }
        }
        self.storage = storage
    }

    /// Creates a repository seeded with application summaries.
    public init(summaries: [ApplicationSummary]) throws {
        var storage: [ApplicationID: ApplicationSummary] = [:]
        for summary in summaries {
            guard storage.updateValue(summary, forKey: summary.id) == nil else {
                throw RepositoryError.conflict(
                    resource: .application,
                    id: summary.id.value
                )
            }
        }
        self.storage = storage
    }

    /// Returns application summaries in stable identifier order.
    public func applicationSummaries() async throws -> [ApplicationSummary] {
        orderedSummaries()
    }

    /// Returns seeded and subsequently saved applications in stable identifier order.
    public func applications() async throws -> [Application] {
        try await applicationSummaries().map(\.application)
    }

    /// Returns one application or throws when it does not exist.
    public func application(id: ApplicationID) async throws -> Application {
        guard let summary = storage[id] else {
            throw RepositoryError.notFound(resource: .application, id: id.value)
        }
        return summary.application
    }

    /// Creates an application only when its identifier is unused.
    public func create(_ application: Application) async throws {
        guard storage[application.id] == nil else {
            throw RepositoryError.conflict(resource: .application, id: application.id.value)
        }
        try requireFreeBundleIdentifier(of: application)
        storage[application.id] = try ApplicationSummary(
            application: application,
            dedicationCount: 0
        )
        observers.send(orderedSummaries(), to: true)
    }

    /// Creates or replaces an in-memory application.
    public func save(_ application: Application) async throws {
        try requireFreeBundleIdentifier(of: application)
        let previous = storage[application.id]
        storage[application.id] = try ApplicationSummary(
            application: application,
            dedicationCount: previous?.dedicationCount ?? 0
        )
        observers.send(orderedSummaries(), to: true)
    }

    /// Deletes an in-memory application or throws when it does not exist.
    public func deleteApplication(id: ApplicationID) async throws {
        guard storage.removeValue(forKey: id) != nil else {
            throw RepositoryError.notFound(resource: .application, id: id.value)
        }
        observers.send(orderedSummaries(), to: true)
    }

    /// Emits the summaries now and after each change.
    public func applicationSummaryChanges()
        -> AsyncThrowingStream<[ApplicationSummary], any Error>
    {
        let (stream, continuation) = AsyncThrowingStream<[ApplicationSummary], any Error>
            .makeStream(bufferingPolicy: .bufferingNewest(1))
        let token = UUID()
        observers.add(token, key: true) { continuation.yield($0) }
        continuation.onTermination = { _ in Task { await self.removeObserver(token) } }
        continuation.yield(orderedSummaries())
        return stream
    }

    private func requireFreeBundleIdentifier(of application: Application) throws {
        let identifier = application.bundleIdentifier.lowercased()
        let isTaken = storage.values.contains {
            $0.id != application.id && $0.application.bundleIdentifier.lowercased() == identifier
        }
        guard !isTaken else {
            throw RepositoryError.conflict(
                resource: .bundleIdentifier, id: application.bundleIdentifier)
        }
    }

    private func orderedSummaries() -> [ApplicationSummary] {
        storage.values.sorted { $0.id.value < $1.id.value }
    }

    private func removeObserver(_ token: UUID) {
        observers.remove(token)
    }
}
