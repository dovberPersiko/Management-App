import DedicationsDomain

/// Keeps content for as long as the app runs.
public actor MemoryDedicationsCache: DedicationsCache {
    private var storage: [ApplicationID: PublishedContent] = [:]

    /// Creates an empty cache.
    public init() {}

    /// The stored content.
    public func cachedContent(applicationId: ApplicationID) -> PublishedContent? {
        storage[applicationId]
    }

    /// Replaces the stored content.
    public func store(_ content: PublishedContent, applicationId: ApplicationID) {
        storage[applicationId] = content
    }

    /// Forgets the stored content.
    public func removeContent(applicationId: ApplicationID) {
        storage[applicationId] = nil
    }
}
