/// Identifies the version of a dedication record that a caller has seen.
///
/// A write based on an older version is refused with `RepositoryError.conflict`, so that one
/// device never silently overwrites another.
public struct DedicationRecordReference: Hashable, Sendable {
    /// The application that owns the record.
    public let applicationId: ApplicationID
    /// The record's identifier.
    public let id: DedicationID
    /// The record's `revision` when the caller read it.
    public let revision: Int

    /// Creates a reference to one version of a record.
    public init(applicationId: ApplicationID, id: DedicationID, revision: Int) {
        self.applicationId = applicationId
        self.id = id
        self.revision = revision
    }
}
