import DedicationsDomain
@preconcurrency import FirebaseFirestore

/// Firestore-backed, read-only consumer access to published dedications.
public final class FirebasePublishedDedicationsRepository:
    PublishedDedicationsRepository, @unchecked Sendable
{
    private let firestore: Firestore

    /// Creates a repository after Firebase has been configured.
    public init(firestore: Firestore = Firestore.firestore()) {
        self.firestore = firestore
    }

    /// Fetches deterministically ordered public dedications from the server. Type titles come
    /// from the public catalog, which all applications share.
    public func publishedDedications(
        applicationId: ApplicationID
    ) async throws -> [PublishedDedication] {
        try await FirestoreRepositorySupport.perform {
            let application = try await firestore.publishedApplicationDocument(applicationId)
                .getDocument(source: .server)
            guard application.exists else {
                return []
            }
            try FirestoreRepositorySupport.decode(
                PublishedApplicationDocument.self,
                from: application
            )
            .validateSchemaVersion()

            let dedications = try await firestore.publishedDedicationCollection(applicationId)
                .order(by: "sortOrder")
                .order(by: FieldPath.documentID())
                .getDocuments(source: .server)
            guard !dedications.isEmpty else {
                return []
            }
            let types = try await firestore.publishedTypeCollection.getDocuments(source: .server)
            let titles = Dictionary(
                uniqueKeysWithValues: try types.documents.map { snapshot in
                    let type = try FirestoreRepositorySupport.decode(
                        PublishedDedicationTypeDocument.self,
                        from: snapshot
                    )
                    return (snapshot.documentID, type.localizedTitles)
                }
            )

            return try dedications.documents.map { snapshot in
                try FirestoreRepositorySupport.stored(snapshot) {
                    let document = try FirestoreRepositorySupport.decode(
                        PublishedDedicationDocument.self,
                        from: snapshot
                    )
                    guard let typeTitles = titles[document.typeId] else {
                        throw RepositoryError.invalidData(
                            reason: "The type \(document.typeId) is not in the public catalog.")
                    }
                    return try document.domainValue(
                        id: DedicationID(snapshot.documentID),
                        applicationId: applicationId,
                        typeTitles: typeTitles
                    )
                }
            }
        }
    }
}
