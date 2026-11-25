/// Public, read-only access to dedications available to consumer applications.
public protocol PublishedDedicationsRepository: Sendable {
    /// Returns published dedications for one application.
    func publishedDedications(applicationId: ApplicationID) async throws -> [PublishedDedication]
}
