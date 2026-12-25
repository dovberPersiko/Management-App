import DedicationsDomain
import Foundation

/// Actor-backed dedication records for tests, previews, and local development.
public actor InMemoryDedicationRecordsRepository: DedicationRecordsRepository {
    private var storage: [DedicationStorageKey: DedicationRecord]
    private var observers = ObserverRegistry<ApplicationID, [DedicationRecord]>()
    private let applications: any ApplicationsRepository
    private let now: @Sendable () -> Date

    /// Creates a repository that reads application languages from `applications`.
    public init(
        applications: any ApplicationsRepository,
        records: [DedicationRecord] = [],
        now: @escaping @Sendable () -> Date = { Date.now }
    ) throws {
        var storage: [DedicationStorageKey: DedicationRecord] = [:]
        for record in records {
            let key = DedicationStorageKey(
                applicationId: record.applicationId,
                dedicationId: record.id
            )
            guard storage.updateValue(record, forKey: key) == nil else {
                throw RepositoryError.conflict(resource: .dedication, id: key.repositoryIdentifier)
            }
        }
        self.storage = storage
        self.applications = applications
        self.now = now
    }

    /// The number of streams that are still being observed.
    public var observerCount: Int {
        observers.count
    }

    /// Returns every record in display order.
    public func records(applicationId: ApplicationID) -> [DedicationRecord] {
        storage.values
            .filter { $0.applicationId == applicationId }
            .sorted { lhs, rhs in
                if lhs.sortOrder == rhs.sortOrder {
                    lhs.id.value < rhs.id.value
                } else {
                    lhs.sortOrder < rhs.sortOrder
                }
            }
    }

    /// Returns one record.
    public func record(
        id: DedicationID,
        applicationId: ApplicationID
    ) throws -> DedicationRecord {
        let key = DedicationStorageKey(applicationId: applicationId, dedicationId: id)
        guard let record = storage[key] else {
            throw RepositoryError.notFound(resource: .dedication, id: key.repositoryIdentifier)
        }
        return record
    }

    /// Creates a draft at the end of the list.
    public func create(
        _ content: DedicationContent,
        id: DedicationID,
        applicationId: ApplicationID
    ) async throws -> DedicationRecord {
        let application = try await applications.application(id: applicationId)
        return try insertDraft(
            content.restricted(to: application.supportedLanguages),
            id: id,
            applicationId: applicationId
        )
    }

    /// Replaces the draft.
    public func updateDraft(
        _ content: DedicationContent,
        of reference: DedicationRecordReference
    ) async throws -> DedicationRecord {
        // Read the application first: the change itself must run without suspending.
        let application = try await applications.application(id: reference.applicationId)
        let draft = try content.restricted(to: application.supportedLanguages)
        return try change(reference) { try $0.editingDraft(draft, at: now()) }
    }

    /// Makes the draft public.
    public func publish(
        _ reference: DedicationRecordReference
    ) async throws -> DedicationRecord {
        // Read the application first: the change itself must run without suspending.
        let application = try await applications.application(id: reference.applicationId)
        return try change(reference) { try $0.publishing(in: application, at: now()) }
    }

    /// Withdraws the public version.
    public func unpublish(_ reference: DedicationRecordReference) throws -> DedicationRecord {
        try change(reference) { try $0.unpublishing(at: now()) }
    }

    /// Retires a dedication.
    public func archive(_ reference: DedicationRecordReference) throws -> DedicationRecord {
        try change(reference) { try $0.archiving(at: now()) }
    }

    /// Returns an archived dedication to draft.
    public func unarchive(_ reference: DedicationRecordReference) throws -> DedicationRecord {
        try change(reference) { try $0.unarchiving(at: now()) }
    }

    /// Soft-deletes a record.
    public func delete(_ reference: DedicationRecordReference) throws -> DedicationRecord {
        try change(reference) { try $0.deleting(at: now()) }
    }

    /// Restores a soft-deleted record.
    public func restore(_ reference: DedicationRecordReference) throws -> DedicationRecord {
        try change(reference) { try $0.restoringDeleted(at: now()) }
    }

    /// Removes a soft-deleted record.
    public func deletePermanently(_ reference: DedicationRecordReference) throws {
        guard try current(reference).deletedAt != nil else {
            throw DomainValidationError.dedicationNotDeleted
        }
        storage[
            DedicationStorageKey(
                applicationId: reference.applicationId,
                dedicationId: reference.id
            )
        ] = nil
        notify(reference.applicationId)
    }

    /// Moves a record after another one.
    public func move(
        _ id: DedicationID,
        after anchor: DedicationID?,
        applicationId: ApplicationID
    ) throws {
        let ordered = records(applicationId: applicationId).filter { $0.deletedAt == nil }
        for required in [id, anchor].compactMap({ $0 })
        where !ordered.contains(where: { $0.id == required }) {
            let key = DedicationStorageKey(applicationId: applicationId, dedicationId: required)
            throw RepositoryError.notFound(resource: .dedication, id: key.repositoryIdentifier)
        }

        let changes = DisplayOrder.positions(
            moving: id,
            after: anchor,
            in: ordered.map { (id: $0.id, position: $0.sortOrder) }
        )
        guard !changes.isEmpty else {
            return
        }
        let date = now()
        for record in ordered {
            if let position = changes[record.id] {
                let key = DedicationStorageKey(
                    applicationId: applicationId,
                    dedicationId: record.id
                )
                storage[key] = try record.reordering(to: position, at: date)
            }
        }
        notify(applicationId)
    }

    /// Creates a draft in another application.
    public func copy(
        _ id: DedicationID,
        from sourceId: ApplicationID,
        to targetId: ApplicationID,
        newId: DedicationID
    ) async throws -> DedicationRecord {
        let target = try await applications.application(id: targetId)
        let source = try record(id: id, applicationId: sourceId)
        guard source.deletedAt == nil else {
            throw DomainValidationError.dedicationDeleted
        }
        return try insertDraft(
            source.draft.restricted(to: target.supportedLanguages),
            id: newId,
            applicationId: targetId
        )
    }

    /// Emits the records now and after each change.
    public func recordChanges(
        applicationId: ApplicationID
    ) -> AsyncThrowingStream<[DedicationRecord], any Error> {
        let (stream, continuation) = AsyncThrowingStream<[DedicationRecord], any Error>
            .makeStream(bufferingPolicy: .bufferingNewest(1))
        let token = UUID()
        observers.add(token, key: applicationId) { continuation.yield($0) }
        continuation.onTermination = { _ in Task { await self.removeObserver(token) } }
        continuation.yield(records(applicationId: applicationId))
        return stream
    }

    private func insertDraft(
        _ content: DedicationContent,
        id: DedicationID,
        applicationId: ApplicationID
    ) throws -> DedicationRecord {
        let key = DedicationStorageKey(applicationId: applicationId, dedicationId: id)
        guard storage[key] == nil else {
            throw RepositoryError.conflict(resource: .dedication, id: key.repositoryIdentifier)
        }
        let record = try DedicationRecord(
            newDraft: content,
            id: id,
            applicationId: applicationId,
            sortOrder: DisplayOrder.positionAtEnd(
                of: records(applicationId: applicationId).map(\.sortOrder)
            ),
            createdAt: now()
        )
        storage[key] = record
        notify(applicationId)
        return record
    }

    /// The stored record, when the caller's version of it is still the latest.
    private func current(_ reference: DedicationRecordReference) throws -> DedicationRecord {
        let record = try record(id: reference.id, applicationId: reference.applicationId)
        guard record.revision == reference.revision else {
            let key = DedicationStorageKey(
                applicationId: reference.applicationId,
                dedicationId: reference.id
            )
            throw RepositoryError.conflict(resource: .dedication, id: key.repositoryIdentifier)
        }
        return record
    }

    private func change(
        _ reference: DedicationRecordReference,
        _ apply: (DedicationRecord) throws -> DedicationRecord
    ) throws -> DedicationRecord {
        let changed = try apply(current(reference))
        storage[
            DedicationStorageKey(
                applicationId: reference.applicationId,
                dedicationId: reference.id
            )
        ] = changed
        notify(reference.applicationId)
        return changed
    }

    private func notify(_ applicationId: ApplicationID) {
        observers.send(records(applicationId: applicationId), to: applicationId)
    }

    private func removeObserver(_ token: UUID) {
        observers.remove(token)
    }
}
