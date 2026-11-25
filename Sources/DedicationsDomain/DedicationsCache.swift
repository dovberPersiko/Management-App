/// Local cache operations used by the consumer SDK.
public protocol DedicationsCache: Sendable {
    /// Returns cached dedications, or `nil` when no entry exists.
    func cachedDedications(applicationId: ApplicationID) async throws -> [PublishedDedication]?

    /// Replaces the cached dedications for one application.
    func store(_ dedications: [PublishedDedication], applicationId: ApplicationID) async throws

    /// Removes the cached dedications for one application.
    func removeDedications(applicationId: ApplicationID) async throws
}
