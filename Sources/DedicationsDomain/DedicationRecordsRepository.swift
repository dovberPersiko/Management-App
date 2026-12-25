/// Administrative storage of dedication records and every change that can be made to them.
///
/// Callers ask for a change instead of writing a whole record. Each implementation applies the
/// matching `DedicationRecord` method to the stored record in one atomic step, so the status
/// transitions cannot be bypassed and public content changes together with the record.
///
/// Every method throws `RepositoryError`, `DomainValidationError` or `CancellationError`.
/// A missing record is `notFound`, and a stale reference or a reused identifier is `conflict`.
public protocol DedicationRecordsRepository: Sendable {
    /// Returns every record of an application, including archived and soft-deleted ones,
    /// in display order.
    func records(applicationId: ApplicationID) async throws -> [DedicationRecord]

    /// Returns one record.
    func record(id: DedicationID, applicationId: ApplicationID) async throws -> DedicationRecord

    /// Creates a draft at the end of the application's list.
    func create(
        _ content: DedicationContent,
        id: DedicationID,
        applicationId: ApplicationID
    ) async throws -> DedicationRecord

    /// Replaces the draft. The public version does not change.
    func updateDraft(
        _ content: DedicationContent,
        of reference: DedicationRecordReference
    ) async throws -> DedicationRecord

    /// Makes the draft public. It needs text in the application's default language.
    func publish(_ reference: DedicationRecordReference) async throws -> DedicationRecord

    /// Withdraws the public version and keeps it.
    func unpublish(_ reference: DedicationRecordReference) async throws -> DedicationRecord

    /// Retires a dedication and withdraws its public version.
    func archive(_ reference: DedicationRecordReference) async throws -> DedicationRecord

    /// Returns an archived dedication to draft.
    func unarchive(_ reference: DedicationRecordReference) async throws -> DedicationRecord

    /// Soft-deletes a record and withdraws its public version.
    func delete(_ reference: DedicationRecordReference) async throws -> DedicationRecord

    /// Restores a soft-deleted record without making it public.
    func restore(_ reference: DedicationRecordReference) async throws -> DedicationRecord

    /// Removes a soft-deleted record for good. A record that was not soft-deleted is refused
    /// with `DomainValidationError.dedicationNotDeleted`.
    func deletePermanently(_ reference: DedicationRecordReference) async throws

    /// Moves a record directly after `anchor`, or to the start when `anchor` is `nil`.
    /// Soft-deleted records take no part in ordering.
    ///
    /// A move needs no reference and does not advance revisions. The public position of every
    /// published record that moves changes in the same step, without publishing its draft.
    func move(
        _ id: DedicationID,
        after anchor: DedicationID?,
        applicationId: ApplicationID
    ) async throws

    /// Creates a draft in `targetId` from a record's draft, keeping only the languages the
    /// target supports. Nothing is translated, and the copy is never public.
    func copy(
        _ id: DedicationID,
        from sourceId: ApplicationID,
        to targetId: ApplicationID,
        newId: DedicationID
    ) async throws -> DedicationRecord

    /// Emits the current `records(applicationId:)` and then a new list after each change.
    /// Ending the iteration stops the observation.
    func recordChanges(
        applicationId: ApplicationID
    ) async -> AsyncThrowingStream<[DedicationRecord], any Error>
}
