import DedicationsDomain
@preconcurrency import FirebaseFirestore
import Foundation

/// Firestore-backed dedication records.
///
/// Every change runs in one transaction that writes the record, its public copy and the counters
/// that depend on it, and the security rules check that they agree. Stored content that does not
/// change is never written again, so that it stays identical to its public copy.
public final class FirebaseDedicationRecordsRepository: DedicationRecordsRepository,
    @unchecked Sendable
{
    /// The most records that one transaction renumbers, within the limit on document reads.
    static let renumberingBatchSize = DisplayOrder.repairLimit

    private let firestore: Firestore
    private let listeners = FirestoreListeners()

    /// Creates a repository after Firebase has been configured.
    public init(firestore: Firestore = Firestore.firestore()) {
        self.firestore = firestore
    }

    /// The number of streams that are still being observed.
    public var observerCount: Int {
        listeners.count
    }

    /// Fetches every record of an application in display order.
    public func records(applicationId: ApplicationID) async throws -> [DedicationRecord] {
        try await perform {
            let snapshot = try await recordsQuery(applicationId).getDocuments(source: .server)
            return try snapshot.documents.map {
                try Self.record(from: $0, applicationId: applicationId)
            }
        }
    }

    /// Fetches one record.
    public func record(
        id: DedicationID,
        applicationId: ApplicationID
    ) async throws -> DedicationRecord {
        try await perform {
            let snapshot = try await firestore.recordDocument(id, applicationId: applicationId)
                .getDocument(source: .server)
            guard snapshot.exists else {
                throw RepositoryError.notFound(resource: .dedication, id: id.value)
            }
            return try Self.record(from: snapshot, applicationId: applicationId)
        }
    }

    /// Creates a draft at the end of the application's list. Text in a language the
    /// application does not support is dropped.
    public func create(
        _ content: DedicationContent,
        id: DedicationID,
        applicationId: ApplicationID
    ) async throws -> DedicationRecord {
        try await perform {
            let position = try await positionAtEnd(applicationId)
            let firestore = self.firestore
            try await firestore.performTransaction { transaction in
                let application = try Self.application(
                    applicationId, in: transaction, firestore: firestore)
                let draft = try content.restricted(to: application.supportedLanguages)
                try Self.insertDraft(
                    FirestoreDocumentData.content(draft),
                    typeId: draft.typeId,
                    at: position,
                    id: id,
                    applicationId: applicationId,
                    in: transaction,
                    firestore: firestore
                )
            }
            return try await record(id: id, applicationId: applicationId)
        }
    }

    /// Replaces the draft. Text in a language the application no longer supports is dropped.
    public func updateDraft(
        _ content: DedicationContent,
        of reference: DedicationRecordReference
    ) async throws -> DedicationRecord {
        try await change(reference) { record, application, date in
            try record.editingDraft(
                content.restricted(to: application.supportedLanguages),
                at: date
            )
        }
    }

    /// Makes the draft public.
    public func publish(
        _ reference: DedicationRecordReference
    ) async throws -> DedicationRecord {
        try await change(reference) { record, application, date in
            try record.publishing(in: application, at: date)
        }
    }

    /// Withdraws the public version.
    public func unpublish(
        _ reference: DedicationRecordReference
    ) async throws -> DedicationRecord {
        try await change(reference) { record, _, date in try record.unpublishing(at: date) }
    }

    /// Retires a dedication.
    public func archive(
        _ reference: DedicationRecordReference
    ) async throws -> DedicationRecord {
        try await change(reference) { record, _, date in try record.archiving(at: date) }
    }

    /// Returns an archived dedication to draft.
    public func unarchive(
        _ reference: DedicationRecordReference
    ) async throws -> DedicationRecord {
        try await change(reference) { record, _, date in try record.unarchiving(at: date) }
    }

    /// Soft-deletes a record.
    public func delete(
        _ reference: DedicationRecordReference
    ) async throws -> DedicationRecord {
        try await change(reference) { record, _, date in try record.deleting(at: date) }
    }

    /// Restores a soft-deleted record.
    public func restore(
        _ reference: DedicationRecordReference
    ) async throws -> DedicationRecord {
        try await change(reference) { record, _, date in try record.restoringDeleted(at: date) }
    }

    /// Removes a soft-deleted record.
    public func deletePermanently(_ reference: DedicationRecordReference) async throws {
        try await perform {
            let firestore = self.firestore
            try await refusingStaleWrite(reference) {
                try await firestore.performTransaction { transaction in
                    let applicationId = reference.applicationId
                    let (document, record, _) = try Self.current(
                        reference, in: transaction, firestore: firestore)
                    guard record.deletedAt != nil else {
                        throw DomainValidationError.dedicationNotDeleted
                    }
                    transaction.deleteDocument(document)
                    Self.countRecords(
                        -1, id: reference.id, applicationId: applicationId,
                        in: transaction, firestore: firestore)
                    for typeId in Self.types(of: record) {
                        Self.countReference(
                            -1, to: typeId, id: reference.id, applicationId: applicationId,
                            in: transaction, firestore: firestore)
                    }
                }
            }
        }
    }

    /// Moves a record after another one.
    public func move(
        _ id: DedicationID,
        after anchor: DedicationID?,
        applicationId: ApplicationID
    ) async throws {
        try await perform {
            // Another device may reorder the list between the query and a transaction.
            for _ in 1..<3 {
                do {
                    return try await reorder(id, after: anchor, applicationId: applicationId)
                } catch is OrderChanged {
                    continue
                }
            }
            do {
                try await reorder(id, after: anchor, applicationId: applicationId)
            } catch is OrderChanged {
                throw RepositoryError.conflict(resource: .dedication, id: id.value)
            }
        }
    }

    /// Creates a draft in another application from a record's draft.
    public func copy(
        _ id: DedicationID,
        from sourceId: ApplicationID,
        to targetId: ApplicationID,
        newId: DedicationID
    ) async throws -> DedicationRecord {
        try await perform {
            let position = try await positionAtEnd(targetId)
            let firestore = self.firestore
            try await firestore.performTransaction { transaction in
                let target = try Self.application(
                    targetId, in: transaction, firestore: firestore)
                let snapshot = try transaction.getDocument(
                    firestore.recordDocument(id, applicationId: sourceId))
                guard snapshot.exists else {
                    throw RepositoryError.notFound(resource: .dedication, id: id.value)
                }
                let source = try Self.record(from: snapshot, applicationId: sourceId)
                guard source.deletedAt == nil else {
                    throw DomainValidationError.dedicationDeleted
                }
                let content = try source.draft.restricted(to: target.supportedLanguages)
                var data = try Self.storedMap("draft", of: snapshot)
                let translations = data["translations"] as? [String: Any] ?? [:]
                let kept = Set(content.translations.keys.map(\.value))
                data["translations"] = translations.filter { kept.contains($0.key) }
                try Self.insertDraft(
                    data,
                    typeId: content.typeId,
                    at: position,
                    id: newId,
                    applicationId: targetId,
                    in: transaction,
                    firestore: firestore
                )
            }
            return try await record(id: newId, applicationId: targetId)
        }
    }

    /// Emits the records now and after each change.
    public func recordChanges(
        applicationId: ApplicationID
    ) async -> AsyncThrowingStream<[DedicationRecord], any Error> {
        listeners.changes(of: recordsQuery(applicationId)) { snapshot in
            try snapshot.documents.map {
                try Self.record(from: $0, applicationId: applicationId)
            }
        }
    }

    // MARK: - Changes

    /// Applies a `DedicationRecord` method to the stored record and writes what it changed.
    private func change(
        _ reference: DedicationRecordReference,
        _ apply:
            @escaping @Sendable (DedicationRecord, Application, Date) throws -> DedicationRecord
    ) async throws -> DedicationRecord {
        try await perform {
            let firestore = self.firestore
            try await refusingStaleWrite(reference) {
                try await firestore.performTransaction { transaction in
                    let applicationId = reference.applicationId
                    let application = try Self.application(
                        applicationId, in: transaction, firestore: firestore)
                    let (document, before, snapshot) = try Self.current(
                        reference, in: transaction, firestore: firestore)
                    let after = try apply(before, application, Date.now)
                    let gained = Self.types(of: after).subtracting(Self.types(of: before))
                    let released = Self.types(of: before).subtracting(Self.types(of: after))
                    for typeId in gained {
                        try Self.requireActiveType(
                            typeId, in: transaction, firestore: firestore)
                    }

                    var update: [String: Any] = [
                        "revision": after.revision,
                        "updatedAt": FieldValue.serverTimestamp(),
                    ]
                    if after.status != before.status {
                        update["status"] = after.status.rawValue
                    }
                    if after.draft != before.draft {
                        update["draft"] = FirestoreDocumentData.content(after.draft)
                    }
                    // Only publishing changes the published version, and it takes the draft.
                    let publishes = after.published != before.published
                    if publishes {
                        update["published"] = try Self.storedMap("draft", of: snapshot)
                    }
                    if (after.deletedAt == nil) != (before.deletedAt == nil) {
                        update["deletedAt"] =
                            after.deletedAt == nil
                            ? FieldValue.delete() : FieldValue.serverTimestamp()
                    }
                    transaction.updateData(update, forDocument: document)

                    let wasPublic = before.publicContent != nil
                    let isPublic = after.publicContent != nil
                    let publicDocument =
                        firestore
                        .publishedDedicationCollection(applicationId)
                        .document(reference.id.value)
                    var changesPublicData = false
                    if isPublic, publishes || !wasPublic {
                        let content = try Self.storedMap(
                            publishes ? "draft" : "published", of: snapshot)
                        transaction.setData(
                            FirestoreDocumentData.publishedDedication(
                                content, sortOrder: after.sortOrder),
                            forDocument: publicDocument
                        )
                        changesPublicData = true
                    } else if wasPublic, !isPublic {
                        transaction.deleteDocument(publicDocument)
                        changesPublicData = true
                    }
                    if changesPublicData, application.isActive {
                        Self.advanceRevision(
                            of: applicationId, in: transaction, firestore: firestore)
                    }

                    for typeId in gained {
                        Self.countReference(
                            1, to: typeId, id: reference.id, applicationId: applicationId,
                            in: transaction, firestore: firestore)
                    }
                    for typeId in released {
                        Self.countReference(
                            -1, to: typeId, id: reference.id, applicationId: applicationId,
                            in: transaction, firestore: firestore)
                    }
                }
            }
            return try await record(
                id: reference.id, applicationId: reference.applicationId)
        }
    }

    /// The rules may refuse a write that lost a race before Firestore can run it again. The
    /// caller is then told that its copy was stale.
    private func refusingStaleWrite(
        _ reference: DedicationRecordReference,
        _ write: () async throws -> Void
    ) async throws {
        do {
            try await write()
        } catch {
            guard FirestoreRepositorySupport.map(error) as? RepositoryError == .forbidden,
                let current = try? await record(
                    id: reference.id, applicationId: reference.applicationId),
                current.revision != reference.revision
            else {
                throw error
            }
            throw RepositoryError.conflict(resource: .dedication, id: reference.id.value)
        }
    }

    private static func insertDraft(
        _ draft: [String: Any],
        typeId: DedicationTypeID,
        at position: Int,
        id: DedicationID,
        applicationId: ApplicationID,
        in transaction: Transaction,
        firestore: Firestore
    ) throws {
        let document = firestore.recordDocument(id, applicationId: applicationId)
        guard try !transaction.getDocument(document).exists else {
            throw RepositoryError.conflict(resource: .dedication, id: id.value)
        }
        try requireActiveType(typeId, in: transaction, firestore: firestore)

        transaction.setData(
            [
                "status": PublicationStatus.draft.rawValue,
                "draft": draft,
                "sortOrder": position,
                "revision": 0,
                "createdAt": FieldValue.serverTimestamp(),
                "updatedAt": FieldValue.serverTimestamp(),
            ],
            forDocument: document
        )
        countRecords(
            1, id: id, applicationId: applicationId, in: transaction, firestore: firestore)
        countReference(
            1, to: typeId, id: id, applicationId: applicationId,
            in: transaction, firestore: firestore)
    }

    // MARK: - Ordering

    private func reorder(
        _ id: DedicationID,
        after anchor: DedicationID?,
        applicationId: ApplicationID
    ) async throws {
        let ordered = try await records(applicationId: applicationId)
            .filter { $0.deletedAt == nil }
        for required in [id, anchor].compactMap({ $0 })
        where !ordered.contains(where: { $0.id == required }) {
            throw RepositoryError.notFound(resource: .dedication, id: required.value)
        }
        let changes = DisplayOrder.positions(
            moving: id,
            after: anchor,
            in: ordered.map { (id: $0.id, position: $0.sortOrder) }
        )
        let previous = Dictionary(uniqueKeysWithValues: ordered.map { ($0.id, $0.sortOrder) })

        if changes.count <= Self.renumberingBatchSize {
            var target = ordered.map(\.id).filter { $0 != id }
            target.insert(id, at: anchor.flatMap { target.firstIndex(of: $0) }.map { $0 + 1 } ?? 0)
            // The new positions are right only while the records around them stay put.
            let neighbors = Set(changes.keys).union([id])
                .compactMap { target.firstIndex(of: $0) }
                .flatMap { [$0 - 1, $0 + 1] }
                .filter(target.indices.contains)
                .map { target[$0] }
            try await write(
                changes, between: neighbors, expecting: previous, applicationId: applicationId)
            return
        }

        // There is no room near the new place. The list is first renumbered in its current order
        // above its highest position, from the last record to the first, so that every step shows
        // the old order. The move then has room and happens in one transaction.
        let start = DisplayOrder.positionAtEnd(of: ordered.map(\.sortOrder))
        var remaining = Array(ordered.map(\.id).enumerated())
        while !remaining.isEmpty {
            let batch = remaining.suffix(Self.renumberingBatchSize)
            remaining.removeLast(batch.count)
            try await write(
                Dictionary(
                    uniqueKeysWithValues: batch.map {
                        ($0.element, start + $0.offset * DisplayOrder.spacing)
                    }),
                between: [],
                expecting: previous,
                applicationId: applicationId
            )
        }
        try await reorder(id, after: anchor, applicationId: applicationId)
    }

    /// Writes new positions, unless one of the records, or of the neighbors it goes between,
    /// has moved since `previous` was read.
    private func write(
        _ positions: [DedicationID: Int],
        between neighbors: [DedicationID],
        expecting previous: [DedicationID: Int],
        applicationId: ApplicationID
    ) async throws {
        guard !positions.isEmpty else {
            return
        }
        let firestore = self.firestore
        try await firestore.performTransaction { transaction in
            let application = try Self.application(
                applicationId, in: transaction, firestore: firestore)
            var moved: [(DedicationRecord, DocumentSnapshot, Int)] = []
            for id in Set(positions.keys).union(neighbors) {
                let snapshot = try transaction.getDocument(
                    firestore.recordDocument(id, applicationId: applicationId))
                guard snapshot.exists else {
                    throw OrderChanged()
                }
                let record = try Self.record(from: snapshot, applicationId: applicationId)
                guard record.deletedAt == nil, record.sortOrder == previous[id] else {
                    throw OrderChanged()
                }
                if let position = positions[id] {
                    moved.append((record, snapshot, position))
                }
            }

            var changesPublicData = false
            for (record, snapshot, position) in moved {
                transaction.updateData(
                    ["sortOrder": position, "updatedAt": FieldValue.serverTimestamp()],
                    forDocument: snapshot.reference
                )
                if record.publicContent != nil {
                    transaction.setData(
                        FirestoreDocumentData.publishedDedication(
                            try Self.storedMap("published", of: snapshot),
                            sortOrder: position
                        ),
                        forDocument: firestore.publishedDedicationCollection(applicationId)
                            .document(record.id.value)
                    )
                    changesPublicData = true
                }
            }
            if changesPublicData, application.isActive {
                Self.advanceRevision(of: applicationId, in: transaction, firestore: firestore)
            }
        }
    }

    private func positionAtEnd(_ applicationId: ApplicationID) async throws -> Int {
        let snapshot = try await firestore.recordCollection(applicationId)
            .order(by: "sortOrder", descending: true)
            .limit(to: 1)
            .getDocuments(source: .server)
        let highest = snapshot.documents.compactMap { $0.data()["sortOrder"] as? Int }
        return DisplayOrder.positionAtEnd(of: highest)
    }

    // MARK: - Reading and counting

    private func recordsQuery(_ applicationId: ApplicationID) -> Query {
        firestore.recordCollection(applicationId)
            .order(by: "sortOrder")
            .order(by: FieldPath.documentID())
    }

    private func perform<Value>(_ operation: () async throws -> Value) async throws -> Value {
        try await FirestoreRepositorySupport.perform(
            keepingDomainErrors: true, operation)
    }

    private static func application(
        _ id: ApplicationID,
        in transaction: Transaction,
        firestore: Firestore
    ) throws -> Application {
        let snapshot = try transaction.getDocument(firestore.applicationDocument(id))
        guard snapshot.exists else {
            throw RepositoryError.notFound(resource: .application, id: id.value)
        }
        return try FirebaseApplicationsRepository.summary(from: snapshot).application
    }

    /// The stored record that `reference` describes, unless it has changed since.
    private static func current(
        _ reference: DedicationRecordReference,
        in transaction: Transaction,
        firestore: Firestore
    ) throws -> (DocumentReference, DedicationRecord, DocumentSnapshot) {
        let document = firestore.recordDocument(
            reference.id, applicationId: reference.applicationId)
        let snapshot = try transaction.getDocument(document)
        guard snapshot.exists else {
            throw RepositoryError.notFound(resource: .dedication, id: reference.id.value)
        }
        let record = try record(from: snapshot, applicationId: reference.applicationId)
        guard record.revision == reference.revision else {
            throw RepositoryError.conflict(resource: .dedication, id: reference.id.value)
        }
        return (document, record, snapshot)
    }

    private static func requireActiveType(
        _ id: DedicationTypeID,
        in transaction: Transaction,
        firestore: Firestore
    ) throws {
        let snapshot = try transaction.getDocument(firestore.dedicationTypeDocument(id))
        guard snapshot.exists else {
            throw RepositoryError.notFound(resource: .dedicationType, id: id.value)
        }
        guard try FirebaseDedicationTypesRepository.dedicationType(from: snapshot).isActive
        else {
            throw RepositoryError.conflict(resource: .dedicationType, id: id.value)
        }
    }

    /// The types a record holds. Each counts it once, however many versions use it.
    private static func types(of record: DedicationRecord) -> Set<DedicationTypeID> {
        Set([record.draft.typeId, record.published?.typeId ?? record.draft.typeId])
    }

    private static func record(
        from snapshot: DocumentSnapshot,
        applicationId: ApplicationID
    ) throws -> DedicationRecord {
        try FirestoreRepositorySupport.stored(snapshot) {
            let id = try DedicationID(snapshot.documentID)
            return try FirestoreRepositorySupport.decode(
                DedicationRecordDocument.self,
                from: snapshot
            )
            .domainValue(id: id, applicationId: applicationId)
        }
    }

    private static func storedMap(
        _ field: String,
        of snapshot: DocumentSnapshot
    ) throws -> [String: Any] {
        guard let map = snapshot.data()?[field] as? [String: Any] else {
            throw RepositoryError.invalidData(
                reason: "Firestore document at \(snapshot.reference.path) has no \(field).")
        }
        return map
    }

    private static func countRecords(
        _ delta: Int,
        id: DedicationID,
        applicationId: ApplicationID,
        in transaction: Transaction,
        firestore: Firestore
    ) {
        transaction.updateData(
            [
                "dedicationCount": FieldValue.increment(Int64(delta)),
                "lastDedication": id.value,
            ],
            forDocument: firestore.applicationDocument(applicationId)
        )
    }

    private static func countReference(
        _ delta: Int,
        to typeId: DedicationTypeID,
        id: DedicationID,
        applicationId: ApplicationID,
        in transaction: Transaction,
        firestore: Firestore
    ) {
        transaction.updateData(
            [
                "referenceCount": FieldValue.increment(Int64(delta)),
                "lastReference": [
                    "appId": applicationId.value,
                    "dedicationId": id.value,
                ],
            ],
            forDocument: firestore.dedicationTypeDocument(typeId)
        )
    }

    private static func advanceRevision(
        of applicationId: ApplicationID,
        in transaction: Transaction,
        firestore: Firestore
    ) {
        transaction.updateData(
            ["revision": FieldValue.serverTimestamp()],
            forDocument: firestore.publishedApplicationDocument(applicationId)
        )
    }
}

/// The list was reordered by someone else while a move was being prepared.
private struct OrderChanged: Error {}
