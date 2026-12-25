import DedicationsDomain
@preconcurrency import FirebaseFirestore

/// Firestore-backed administrative dedication-type storage.
///
/// Each change writes the type, its public copy and the catalog revision in one transaction, so
/// a rename never takes public content away.
public final class FirebaseDedicationTypesRepository: DedicationTypesObserving, @unchecked Sendable
{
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

    /// Fetches all administrative dedication types from the server.
    public func dedicationTypes() async throws -> [DedicationType] {
        try await FirestoreRepositorySupport.perform {
            let snapshot = try await typesQuery().getDocuments(source: .server)
            return try snapshot.documents.map { try Self.dedicationType(from: $0) }
        }
    }

    /// Fetches how many dedications use each type.
    public func referenceCounts() async throws -> [DedicationTypeID: Int] {
        try await FirestoreRepositorySupport.perform {
            let snapshot = try await typesQuery().getDocuments(source: .server)
            return try snapshot.documents.reduce(into: [:]) { counts, document in
                let type = try Self.dedicationType(from: document)
                counts[type.id] = document.data()["referenceCount"] as? Int ?? 0
            }
        }
    }

    /// Fetches one administrative dedication type from the server.
    public func dedicationType(id: DedicationTypeID) async throws -> DedicationType {
        try await FirestoreRepositorySupport.perform {
            let snapshot = try await firestore.dedicationTypeDocument(id)
                .getDocument(source: .server)
            guard snapshot.exists else {
                throw RepositoryError.notFound(resource: .dedicationType, id: id.value)
            }
            return try Self.dedicationType(from: snapshot)
        }
    }

    /// Creates a type, or replaces everything but the position of an existing one. An archived
    /// type stays public, so that existing dedications keep their labels.
    public func save(_ dedicationType: DedicationType) async throws {
        try await FirestoreRepositorySupport.perform {
            let firestore = self.firestore
            try await firestore.performTransaction { transaction in
                let reference = firestore.dedicationTypeDocument(dedicationType.id)
                let snapshot = try transaction.getDocument(reference)
                // Another device may have reordered the list since the caller read the type.
                let type =
                    snapshot.exists
                    ? try dedicationType.moved(
                        to: Self.dedicationType(from: snapshot).sortOrder)
                    : dedicationType
                var data = FirestoreDocumentData.dedicationType(type)
                data["updatedAt"] = FieldValue.serverTimestamp()
                // The archive date is set once, and cleared when the type becomes active.
                let isArchived = snapshot.data()?["archivedAt"] != nil
                if !type.isActive, !isArchived {
                    data["archivedAt"] = FieldValue.serverTimestamp()
                } else if type.isActive, isArchived {
                    data["archivedAt"] = FieldValue.delete()
                }
                if snapshot.exists {
                    transaction.updateData(data, forDocument: reference)
                } else {
                    data["createdAt"] = FieldValue.serverTimestamp()
                    data["referenceCount"] = 0
                    transaction.setData(data, forDocument: reference)
                }
                transaction.setData(
                    FirestoreDocumentData.publishedDedicationType(type),
                    forDocument: firestore.publishedTypeCollection.document(type.id.value)
                )
                transaction.setData(
                    FirestoreDocumentData.publishedCatalog(),
                    forDocument: firestore.publishedCatalogDocument
                )
            }
        }
    }

    /// Deletes a type that no dedication references.
    public func deleteDedicationType(id: DedicationTypeID) async throws {
        try await FirestoreRepositorySupport.perform {
            let firestore = self.firestore
            try await firestore.performTransaction { transaction in
                let reference = firestore.dedicationTypeDocument(id)
                let snapshot = try transaction.getDocument(reference)
                guard snapshot.exists else {
                    throw RepositoryError.notFound(resource: .dedicationType, id: id.value)
                }
                guard snapshot.data()?["referenceCount"] as? Int == 0 else {
                    throw RepositoryError.conflict(resource: .dedicationType, id: id.value)
                }
                transaction.deleteDocument(reference)
                transaction.deleteDocument(firestore.publishedTypeCollection.document(id.value))
                transaction.setData(
                    FirestoreDocumentData.publishedCatalog(),
                    forDocument: firestore.publishedCatalogDocument
                )
            }
        }
    }

    /// Moves a type, writing only positions, the public copies and the catalog revision.
    public func moveDedicationType(
        id: DedicationTypeID,
        after anchor: DedicationTypeID?
    ) async throws {
        // Another device may reorder the list between the query and the transaction.
        for _ in 1..<3 {
            do {
                return try await reorder(id, after: anchor)
            } catch RepositoryError.conflict {
                continue
            }
        }
        try await reorder(id, after: anchor)
    }

    private func reorder(_ id: DedicationTypeID, after anchor: DedicationTypeID?) async throws {
        let types = try await dedicationTypes()
        for required in [id, anchor].compactMap(\.self)
        where !types.contains(where: { $0.id == required }) {
            throw RepositoryError.notFound(resource: .dedicationType, id: required.value)
        }
        let changes = DisplayOrder.positions(
            moving: id,
            after: anchor,
            in: types.map { (id: $0.id, position: $0.sortOrder) }
        )
        guard !changes.isEmpty else {
            return
        }
        try await FirestoreRepositorySupport.perform {
            let firestore = self.firestore
            try await firestore.performTransaction { transaction in
                var moved: [DedicationType] = []
                // The new positions are right only while the whole short list stays put.
                for type in types {
                    let snapshot = try transaction.getDocument(
                        firestore.dedicationTypeDocument(type.id))
                    guard snapshot.exists else {
                        throw RepositoryError.conflict(
                            resource: .dedicationType, id: type.id.value)
                    }
                    let stored = try Self.dedicationType(from: snapshot)
                    guard stored.sortOrder == type.sortOrder else {
                        throw RepositoryError.conflict(
                            resource: .dedicationType, id: type.id.value)
                    }
                    if let position = changes[type.id] {
                        moved.append(try stored.moved(to: position))
                    }
                }
                for type in moved {
                    transaction.updateData(
                        [
                            "sortOrder": type.sortOrder,
                            "updatedAt": FieldValue.serverTimestamp(),
                        ],
                        forDocument: firestore.dedicationTypeDocument(type.id)
                    )
                    transaction.setData(
                        FirestoreDocumentData.publishedDedicationType(type),
                        forDocument: firestore.publishedTypeCollection.document(type.id.value)
                    )
                }
                transaction.setData(
                    FirestoreDocumentData.publishedCatalog(),
                    forDocument: firestore.publishedCatalogDocument
                )
            }
        }
    }

    /// Emits the types now and after each change.
    public func dedicationTypeChanges() async
        -> AsyncThrowingStream<[DedicationType], any Error>
    {
        listeners.changes(of: typesQuery()) { snapshot in
            try snapshot.documents.map { try Self.dedicationType(from: $0) }
        }
    }

    private func typesQuery() -> Query {
        firestore.dedicationTypeCollection
            .order(by: "sortOrder")
            .order(by: FieldPath.documentID())
    }

    static func dedicationType(from snapshot: DocumentSnapshot) throws -> DedicationType {
        try FirestoreRepositorySupport.stored(snapshot) {
            let id = try DedicationTypeID(snapshot.documentID)
            return try FirestoreRepositorySupport.decode(
                DedicationTypeDocument.self,
                from: snapshot
            )
            .domainValue(id: id)
        }
    }
}
