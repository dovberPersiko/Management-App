import DedicationsDomain

/// Explicit dependencies required by the consumer SDK.
public struct DedicationsKitDependencies: Sendable {
    /// Read-only access to remotely published dedications.
    public let publishedRepository: any PublishedDedicationsRepository
    /// Local persistence used for offline and fallback behavior.
    public let cache: any DedicationsCache

    /// Creates consumer dependencies from replaceable implementations.
    public init(
        publishedRepository: any PublishedDedicationsRepository,
        cache: any DedicationsCache
    ) {
        self.publishedRepository = publishedRepository
        self.cache = cache
    }
}
