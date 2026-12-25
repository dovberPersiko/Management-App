import DedicationsDomain
import Foundation

/// What a client app tells DedicationsKit about itself.
public struct DedicationsConfiguration: Sendable {
    /// Which server to read from.
    public enum Server: Equatable, Sendable {
        /// Cloud Firestore.
        case cloud
        /// A Firestore emulator, for development.
        case emulator(host: String, port: Int)
    }

    /// How content is kept between refreshes.
    public enum Caching: Equatable, Sendable {
        /// In files under `directory`, or the app's caches folder when `nil`.
        case disk(directory: URL?)
        /// Only while the app runs.
        case memory
    }

    /// The Firebase project's identifier.
    public let projectID: String
    /// The project's web API key, which identifies the project and grants nothing.
    public let apiKey: String?
    /// The application's identifier in the administrator app.
    public let applicationID: ApplicationID
    /// The language to show, or `nil` to follow the device.
    public let language: LanguageIdentifier?
    /// How soon after a refresh another one is skipped unless forced.
    public let minimumRefreshInterval: Duration
    /// Which server to read from.
    public let server: Server
    /// How content is kept between refreshes.
    public let caching: Caching

    /// Creates a configuration.
    public init(
        projectID: String,
        apiKey: String? = nil,
        applicationID: ApplicationID,
        language: LanguageIdentifier? = nil,
        minimumRefreshInterval: Duration = .seconds(900),
        server: Server = .cloud,
        caching: Caching = .disk(directory: nil)
    ) {
        self.projectID = projectID
        self.apiKey = apiKey
        self.applicationID = applicationID
        self.language = language
        self.minimumRefreshInterval = minimumRefreshInterval
        self.server = server
        self.caching = caching
    }

    private static var defaultCacheDirectory: URL {
        let caches = FileManager.default.urls(for: .cachesDirectory, in: .userDomainMask).first
        return (caches ?? FileManager.default.temporaryDirectory)
            .appending(path: "DedicationsKit")
    }

    /// The cache this configuration asks for. Projects do not share one.
    func makeCache() -> any DedicationsCache {
        switch caching {
        case .memory:
            MemoryDedicationsCache()
        case .disk(let directory):
            FileDedicationsCache(
                directory: (directory ?? Self.defaultCacheDirectory).appending(path: projectID))
        }
    }
}
