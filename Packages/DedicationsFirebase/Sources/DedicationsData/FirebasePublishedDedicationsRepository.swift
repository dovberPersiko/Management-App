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

    /// Fetches deterministically ordered public dedications from the server.
    public func publishedDedications(
        applicationId: ApplicationID
    ) async throws -> [PublishedDedication] {
        try await FirestoreRepositorySupport.perform {
            let applicationReference = firestore.collection("publishedApps")
                .document(applicationId.value)
            let applicationSnapshot = try await applicationReference.getDocument(source: .server)
            guard applicationSnapshot.exists else {
                return []
            }
            let applicationDocument = try FirestoreRepositorySupport.decode(
                PublishedApplicationDocument.self,
                from: applicationSnapshot
            )
            try applicationDocument.validateSchemaVersion()

            let snapshot = try await applicationReference.collection("dedications")
                .order(by: "sortOrder")
                .order(by: FieldPath.documentID())
                .getDocuments(source: .server)
            return try snapshot.documents.map { snapshot in
                let id = try DedicationID(snapshot.documentID)
                let document = try FirestoreRepositorySupport.decode(
                    PublishedDedicationDocument.self,
                    from: snapshot
                )
                return try document.domainValue(id: id, applicationId: applicationId)
            }
        }
    }
}
