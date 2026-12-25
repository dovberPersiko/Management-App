import DedicationsDomain
import DedicationsTestSupport

/// In-memory records whose list can stop loading, as without a connection.
actor FlakyDedicationRecordsRepository: DedicationRecordsRepository {
    private let base: InMemoryDedicationRecordsRepository
    private var isFailing = false
    private var creationFailure: RepositoryError?

    init(base: InMemoryDedicationRecordsRepository) {
        self.base = base
    }

    func failReads() {
        isFailing = true
    }

    func failCreation(with error: RepositoryError) {
        creationFailure = error
    }

    func records(applicationId: ApplicationID) async throws -> [DedicationRecord] {
        if isFailing {
            throw RepositoryError.unavailable
        }
        return await base.records(applicationId: applicationId)
    }

    func record(id: DedicationID, applicationId: ApplicationID) async throws -> DedicationRecord {
        try await base.record(id: id, applicationId: applicationId)
    }

    func create(
        _ content: DedicationContent,
        id: DedicationID,
        applicationId: ApplicationID
    ) async throws -> DedicationRecord {
        if let creationFailure {
            throw creationFailure
        }
        return try await base.create(content, id: id, applicationId: applicationId)
    }

    func updateDraft(
        _ content: DedicationContent,
        of reference: DedicationRecordReference
    ) async throws -> DedicationRecord {
        try await base.updateDraft(content, of: reference)
    }

    func publish(_ reference: DedicationRecordReference) async throws -> DedicationRecord {
        try await base.publish(reference)
    }

    func unpublish(_ reference: DedicationRecordReference) async throws -> DedicationRecord {
        try await base.unpublish(reference)
    }

    func archive(_ reference: DedicationRecordReference) async throws -> DedicationRecord {
        try await base.archive(reference)
    }

    func unarchive(_ reference: DedicationRecordReference) async throws -> DedicationRecord {
        try await base.unarchive(reference)
    }

    func delete(_ reference: DedicationRecordReference) async throws -> DedicationRecord {
        try await base.delete(reference)
    }

    func restore(_ reference: DedicationRecordReference) async throws -> DedicationRecord {
        try await base.restore(reference)
    }

    func deletePermanently(_ reference: DedicationRecordReference) async throws {
        try await base.deletePermanently(reference)
    }

    func move(
        _ id: DedicationID,
        after anchor: DedicationID?,
        applicationId: ApplicationID
    ) async throws {
        try await base.move(id, after: anchor, applicationId: applicationId)
    }

    func copy(
        _ id: DedicationID,
        from sourceId: ApplicationID,
        to targetId: ApplicationID,
        newId: DedicationID
    ) async throws -> DedicationRecord {
        try await base.copy(id, from: sourceId, to: targetId, newId: newId)
    }

    func recordChanges(
        applicationId: ApplicationID
    ) async -> AsyncThrowingStream<[DedicationRecord], any Error> {
        await base.recordChanges(applicationId: applicationId)
    }
}
