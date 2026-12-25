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

    /// Creates or replaces a type. An inactive type stays public, so that existing dedications
    /// keep their labels.
    public func save(_ dedicationType: DedicationType) async throws {
        try await FirestoreRepositorySupport.perform {
            let firestore = self.firestore
            try await firestore.performTransaction { transaction in
                let reference = firestore.dedicationTypeDocument(dedicationType.id)
                let snapshot = try transaction.getDocument(reference)
                var data = FirestoreDocumentData.dedicationType(dedicationType)
                data["updatedAt"] = FieldValue.serverTimestamp()
                if snapshot.exists {
                    // An active type is no longer archived.
                    if dedicationType.isActive, snapshot.data()?["archivedAt"] != nil {
                        data["archivedAt"] = FieldValue.delete()
                    }
                    transaction.updateData(data, forDocument: reference)
                } else {
                    data["createdAt"] = FieldValue.serverTimestamp()
                    data["referenceCount"] = 0
                    transaction.setData(data, forDocument: reference)
                }
                transaction.setData(
                    FirestoreDocumentData.publishedDedicationType(dedicationType),
                    forDocument: firestore.publishedTypeCollection
                        .document(dedicationType.id.value)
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
