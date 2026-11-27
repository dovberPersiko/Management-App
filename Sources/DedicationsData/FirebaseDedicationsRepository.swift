import DedicationsDomain
@preconcurrency import FirebaseFirestore

/// Firestore-backed administrative dedication storage and publication.
public final class FirebaseDedicationsRepository: DedicationsRepository, @unchecked Sendable {
    private let firestore: Firestore

    /// Creates a repository after Firebase has been configured.
    public init(firestore: Firestore = Firestore.firestore()) {
        self.firestore = firestore
    }

    /// Fetches an application's administrative dedications from the server.
    public func dedications(applicationId: ApplicationID) async throws -> [Dedication] {
        try await FirestoreRepositorySupport.perform {
            let snapshot = try await dedicationCollection(applicationId)
                .order(by: "sortOrder")
                .order(by: FieldPath.documentID())
                .getDocuments(source: .server)
            return try snapshot.documents.map {
                try dedication(from: $0, applicationId: applicationId)
            }
        }
    }

    /// Fetches one application-scoped administrative dedication from the server.
    public func dedication(
        id: DedicationID,
        applicationId: ApplicationID
    ) async throws -> Dedication {
        try await FirestoreRepositorySupport.perform {
            let snapshot = try await dedicationReference(id, applicationId: applicationId)
                .getDocument(source: .server)
            guard snapshot.exists else {
                throw RepositoryError.notFound(resource: .dedication, id: id.value)
            }
            return try dedication(from: snapshot, applicationId: applicationId)
        }
    }

    /// Creates or updates private and staged public dedication records atomically.
    public func save(_ dedication: Dedication) async throws {
        try await FirestoreRepositorySupport.perform {
            let applicationSnapshot = try await applicationReference(dedication.applicationId)
                .getDocument(source: .server)
            guard applicationSnapshot.exists else {
                throw RepositoryError.notFound(
                    resource: .application,
                    id: dedication.applicationId.value
                )
            }
            let application = try application(from: applicationSnapshot)
            try application.validate(dedication: dedication)

            let typeSnapshot = try await dedicationTypeReference(dedication.typeId)
                .getDocument(source: .server)
            guard typeSnapshot.exists else {
                throw RepositoryError.notFound(
                    resource: .dedicationType,
                    id: dedication.typeId.value
                )
            }
            let dedicationType = try dedicationType(from: typeSnapshot)

            let reference = dedicationReference(
                dedication.id, applicationId: dedication.applicationId)
            let snapshot = try await reference.getDocument(source: .server)
            let createdAt = try FirestoreRepositorySupport.creationTimestamp(from: snapshot)
            let shouldStagePublicProjection = dedication.isActive
            guard !shouldStagePublicProjection || dedicationType.isActive else {
                throw RepositoryError.conflict(
                    resource: .dedicationType,
                    id: dedication.typeId.value
                )
            }

            let batch = firestore.batch()
            batch.setData(
                FirestoreDocumentData.administrativeDedication(
                    dedication,
                    createdAt: createdAt
                ),
                forDocument: reference
            )

            let publicReference = publishedDedicationReference(
                dedication.id,
                applicationId: dedication.applicationId
            )
            if shouldStagePublicProjection {
                batch.setData(
                    FirestoreDocumentData.publishedDedication(
                        dedication,
                        dedicationType: dedicationType
                    ),
                    forDocument: publicReference
                )
            } else {
                batch.deleteDocument(publicReference)
            }

            if application.isActive {
                batch.setData(
                    FirestoreDocumentData.publishedApplication(application),
                    forDocument: publishedApplicationReference(application.id)
                )
            }
            try await batch.commit()
        }
    }

    /// Deletes private and staged public dedication records atomically.
    public func deleteDedication(
        id: DedicationID,
        applicationId: ApplicationID
    ) async throws {
        try await FirestoreRepositorySupport.perform {
            let applicationSnapshot = try await applicationReference(applicationId)
                .getDocument(source: .server)
            guard applicationSnapshot.exists else {
                throw RepositoryError.notFound(resource: .application, id: applicationId.value)
            }
            let application = try application(from: applicationSnapshot)

            let reference = dedicationReference(id, applicationId: applicationId)
            let snapshot = try await reference.getDocument(source: .server)
            guard snapshot.exists else {
                throw RepositoryError.notFound(resource: .dedication, id: id.value)
            }

            let batch = firestore.batch()
            batch.deleteDocument(reference)
            batch.deleteDocument(publishedDedicationReference(id, applicationId: applicationId))
            if application.isActive {
                batch.setData(
                    FirestoreDocumentData.publishedApplication(application),
                    forDocument: publishedApplicationReference(applicationId)
                )
            }
            try await batch.commit()
        }
    }

    private func applicationReference(_ id: ApplicationID) -> DocumentReference {
        firestore.collection("apps").document(id.value)
    }

    private func publishedApplicationReference(_ id: ApplicationID) -> DocumentReference {
        firestore.collection("publishedApps").document(id.value)
    }

    private func dedicationCollection(_ applicationId: ApplicationID) -> CollectionReference {
        applicationReference(applicationId).collection("dedications")
    }

    private func dedicationReference(
        _ id: DedicationID,
        applicationId: ApplicationID
    ) -> DocumentReference {
        dedicationCollection(applicationId).document(id.value)
    }

    private func publishedDedicationReference(
        _ id: DedicationID,
        applicationId: ApplicationID
    ) -> DocumentReference {
        publishedApplicationReference(applicationId)
            .collection("dedications")
            .document(id.value)
    }

    private func dedicationTypeReference(_ id: DedicationTypeID) -> DocumentReference {
        firestore.collection("dedicationTypes").document(id.value)
    }

    private func application(from snapshot: DocumentSnapshot) throws -> Application {
        let id = try ApplicationID(snapshot.documentID)
        let document = try FirestoreRepositorySupport.decode(
            AdministrativeApplicationDocument.self,
            from: snapshot
        )
        return try document.domainValue(id: id)
    }

    private func dedication(
        from snapshot: DocumentSnapshot,
        applicationId: ApplicationID
    ) throws -> Dedication {
        let id = try DedicationID(snapshot.documentID)
        let document = try FirestoreRepositorySupport.decode(
            AdministrativeDedicationDocument.self,
            from: snapshot
        )
        return try document.domainValue(id: id, applicationId: applicationId)
    }

    private func dedicationType(from snapshot: DocumentSnapshot) throws -> DedicationType {
        let id = try DedicationTypeID(snapshot.documentID)
        let document = try FirestoreRepositorySupport.decode(
            DedicationTypeDocument.self,
            from: snapshot
        )
        return try document.domainValue(id: id)
    }
}
