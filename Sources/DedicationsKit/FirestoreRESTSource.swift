import DedicationsDomain
import Foundation

#if canImport(FoundationNetworking)
    import FoundationNetworking
#endif

/// Reads public content through Firestore's REST API, without the Firebase SDK and without
/// signing in.
public struct FirestoreRESTSource: PublishedContentSource {
    /// Performs one request and returns the body and the HTTP status.
    typealias Transport = @Sendable (URLRequest) async throws -> (Data, Int)

    private let documents: URL
    private let apiKey: String?
    private let transport: Transport

    /// Creates a source for the configured project.
    public init(configuration: DedicationsConfiguration) {
        self.init(configuration: configuration, transport: Self.network)
    }

    init(configuration: DedicationsConfiguration, transport: @escaping Transport) {
        var components = URLComponents()
        switch configuration.server {
        case .cloud:
            components.scheme = "https"
            components.host = "firestore.googleapis.com"
        case .emulator(let host, let port):
            components.scheme = "http"
            components.host = host
            components.port = port
        }
        // Scheme, host and port always form a URL.
        let root = components.url ?? URL(filePath: "/")
        documents = root.appending(
            path: "v1/projects/\(configuration.projectID)/databases/(default)/documents")
        apiKey = configuration.apiKey
        self.transport = transport
    }

    /// Reads `publishedApps/{id}`.
    public func application(_ id: ApplicationID) async throws -> PublishedApplication? {
        guard let document = try await document("publishedApps/\(id.value)") else {
            return nil
        }
        return try reading(document.name) {
            let fields = try document.decode(PublicDocumentFields.Application.self)
            try requireSupported(fields.schemaVersion)
            return PublishedApplication(
                supportedLanguages: fields.supportedLanguages,
                defaultLanguage: fields.defaultLanguage,
                presentation: fields.presentation,
                revision: fields.revision
            )
        }
    }

    /// Reads `publishedCatalog/current`.
    public func catalogRevision() async throws -> String {
        guard let document = try await document("publishedCatalog/current") else {
            return ""
        }
        return try reading(document.name) {
            let fields = try document.decode(PublicDocumentFields.Catalog.self)
            try requireSupported(fields.schemaVersion)
            return fields.revision
        }
    }

    /// Lists `publishedDedicationTypes`, leaving out types in a newer format.
    public func types() async throws -> [PublishedType] {
        try await list("publishedDedicationTypes").compactMap { document in
            try reading(document.name) {
                guard try !isNewer(document) else {
                    return nil
                }
                let fields = try document.decode(PublicDocumentFields.DedicationType.self)
                try requireSupported(fields.schemaVersion)
                return PublishedType(
                    id: try DedicationTypeID(document.id),
                    localizedTitles: try keyedByLanguage(fields.localizedTitles),
                    sortOrder: fields.sortOrder
                )
            }
        }
    }

    /// Lists `publishedApps/{id}/dedications`, leaving out those only a newer Kit can show, so
    /// that the others keep updating.
    public func dedications(of id: ApplicationID) async throws -> [PublishedDedication] {
        try await list("publishedApps/\(id.value)/dedications").compactMap { document in
            try reading(document.name) {
                guard try !isNewer(document) else {
                    return nil
                }
                let fields = try document.decode(PublicDocumentFields.Dedication.self)
                try requireSupported(fields.schemaVersion)
                // Placements added later are unknown here. A dedication that has no other is
                // for a newer version of the Kit.
                let placements = Set(fields.placements.compactMap(DedicationPlacement.init))
                guard !placements.isEmpty else {
                    return nil
                }
                return try PublishedDedication(
                    id: DedicationID(document.id),
                    applicationId: id,
                    typeId: fields.typeId,
                    typeTitles: [:],
                    translations: try keyedByLanguage(fields.translations).mapValues {
                        try DedicationTranslation(
                            title: $0.title, name: $0.name, description: $0.description)
                    },
                    isFeatured: fields.isFeatured,
                    placements: placements,
                    startDate: fields.startDate,
                    endDate: fields.endDate,
                    sortOrder: fields.sortOrder,
                    publishedAt: fields.publishedAt
                )
            }
        }
    }

    private struct Page: Decodable {
        let documents: [FirestoreRESTDocument]?
        let nextPageToken: String?
    }

    private struct Failure: Decodable {
        struct Body: Decodable {
            let status: String
        }

        let error: Body
    }

    /// One document, or `nil` when it does not exist.
    private func document(_ path: String) async throws -> FirestoreRESTDocument? {
        guard let data = try await get(path, query: []) else {
            return nil
        }
        return try reading(path) {
            try JSONDecoder().decode(FirestoreRESTDocument.self, from: data)
        }
    }

    /// Every document of a collection, however many pages it takes.
    private func list(_ path: String) async throws -> [FirestoreRESTDocument] {
        var all: [FirestoreRESTDocument] = []
        var pageToken: String?
        repeat {
            var query = [URLQueryItem(name: "pageSize", value: "300")]
            if let pageToken {
                query.append(URLQueryItem(name: "pageToken", value: pageToken))
            }
            guard let data = try await get(path, query: query) else {
                throw RepositoryError.operationFailed(reason: "\(path) cannot be listed.")
            }
            let page = try reading(path) { try JSONDecoder().decode(Page.self, from: data) }
            all += page.documents ?? []
            pageToken = page.nextPageToken
        } while pageToken != nil
        return all
    }

    /// The body of a successful response, or `nil` for "not found".
    private func get(_ path: String, query: [URLQueryItem]) async throws -> Data? {
        var url = documents.appending(path: path)
        var items = query
        if let apiKey {
            items.append(URLQueryItem(name: "key", value: apiKey))
        }
        if !items.isEmpty {
            url.append(queryItems: items)
        }
        var request = URLRequest(url: url)
        request.cachePolicy = .reloadIgnoringLocalCacheData
        request.timeoutInterval = 20

        let data: Data
        let status: Int
        do {
            (data, status) = try await transport(request)
        } catch is CancellationError {
            throw CancellationError()
        } catch {
            throw RepositoryError.unavailable
        }
        switch status {
        case 200: return data
        case 404:
            // Only Firestore's own answer means "does not exist", because that clears the cache.
            guard let failure = try? JSONDecoder().decode(Failure.self, from: data),
                failure.error.status == "NOT_FOUND"
            else {
                throw RepositoryError.unavailable
            }
            return nil
        case 401, 403: throw RepositoryError.forbidden
        case 429, 500...599: throw RepositoryError.unavailable
        default: throw RepositoryError.operationFailed(reason: "HTTP status \(status)")
        }
    }

    private func reading<Value>(_ name: String, _ read: () throws -> Value) throws -> Value {
        do {
            return try read()
        } catch {
            throw RepositoryError.invalidData(reason: "\(name): \(error)")
        }
    }

    private func isNewer(_ document: FirestoreRESTDocument) throws -> Bool {
        try document.decode(PublicDocumentFields.Version.self).schemaVersion
            > PublicDocumentFields.schemaVersion
    }

    private func requireSupported(_ version: Int) throws {
        guard version == PublicDocumentFields.schemaVersion else {
            throw RepositoryError.invalidData(reason: "Unsupported schema version \(version)")
        }
    }

    private func keyedByLanguage<Value>(
        _ values: [String: Value]
    ) throws -> [LanguageIdentifier: Value] {
        var keyed: [LanguageIdentifier: Value] = [:]
        for (tag, value) in values {
            let language = try LanguageIdentifier(tag)
            guard keyed.updateValue(value, forKey: language) == nil else {
                throw DomainValidationError.duplicateLanguage(language)
            }
        }
        return keyed
    }

    private static let network: Transport = { request in
        let (data, response) = try await URLSession.shared.data(for: request)
        guard let response = response as? HTTPURLResponse else {
            throw RepositoryError.unavailable
        }
        return (data, response.statusCode)
    }
}
