/// Local cache operations used by the consumer SDK.
public protocol DedicationsCache: Sendable {
    /// Returns the cached content, or `nil` when no entry exists.
    func cachedContent(applicationId: ApplicationID) async throws -> PublishedContent?

    /// Replaces the cached content of one application.
    func store(_ content: PublishedContent, applicationId: ApplicationID) async throws

    /// Removes the cached content of one application.
    func removeContent(applicationId: ApplicationID) async throws
}
