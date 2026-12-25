import DedicationsDomain
@preconcurrency import FirebaseFirestore

/// Firestore-backed administrative dedication-type storage.
public final class FirebaseDedicationTypesRepository: DedicationTypesRepository, @unchecked Sendable
{
    private let firestore: Firestore

    /// Creates a repository after Firebase has been configured.
    public init(firestore: Firestore = Firestore.firestore()) {
        self.firestore = firestore
    }

    /// Fetches all administrative dedication types from the server.
    public func dedicationTypes() async throws -> [DedicationType] {
        try await FirestoreRepositorySupport.perform {
            let snapshot = try await firestore.collection("dedicationTypes")
                .order(by: "sortOrder")
                .order(by: FieldPath.documentID())
                .getDocuments(source: .server)
            return try snapshot.documents.map(dedicationType(from:))
        }
    }

    /// Fetches one administrative dedication type from the server.
    public func dedicationType(id: DedicationTypeID) async throws -> DedicationType {
        try await FirestoreRepositorySupport.perform {
            let snapshot = try await reference(id).getDocument(source: .server)
            guard snapshot.exists else {
                throw RepositoryError.notFound(resource: .dedicationType, id: id.value)
            }
            return try dedicationType(from: snapshot)
        }
    }

    /// Saves a type and fail-closed rebuilds affected public projections.
    public func save(_ dedicationType: DedicationType) async throws {
        try await FirestoreRepositorySupport.perform {
            let reference = reference(dedicationType.id)
            let snapshot = try await reference.getDocument(source: .server)
            let createdAt = try FirestoreRepositorySupport.creationTimestamp(from: snapshot)
            let existing = try snapshot.exists ? self.dedicationType(from: snapshot) : nil
            let requiresRepublishing =
                existing.map {
                    $0.localizedTitles != dedicationType.localizedTitles
                        || $0.isActive != dedicationType.isActive
                } ?? false

            guard requiresRepublishing else {
                try await reference.setData(
                    FirestoreDocumentData.dedicationType(
                        dedicationType,
                        createdAt: createdAt
                    )
                )
                return
            }

            let affected = try await activeReferences(to: dedicationType.id)
            guard dedicationType.isActive || affected.isEmpty else {
                throw RepositoryError.conflict(
                    resource: .dedicationType,
                    id: dedicationType.id.value
                )
            }

            var visibleApplications: [ApplicationID: Application] = [:]
            for projection in affected where projection.application.isActive {
                visibleApplications[projection.application.id] = projection.application
            }
            for application in visibleApplications.values {
                try await publishedApplicationReference(application.id).delete()
            }

            try await reference.setData(
                FirestoreDocumentData.dedicationType(
                    dedicationType,
                    createdAt: createdAt
                )
            )

            for projection in affected {
                try await publishedDedicationReference(
                    projection.dedication.id,
                    applicationId: projection.application.id
                ).setData(
                    FirestoreDocumentData.publishedDedication(
                        projection.dedication,
                        dedicationType: dedicationType
                    )
                )
                try Task.checkCancellation()
            }

            for application in visibleApplications.values {
                try await publishedApplicationReference(application.id).setData(
                    FirestoreDocumentData.publishedApplication(application)
                )
            }
        }
    }

    /// Deletes a type after verifying that no dedication references it.
    public func deleteDedicationType(id: DedicationTypeID) async throws {
        try await FirestoreRepositorySupport.perform {
            let typeSnapshot = try await reference(id).getDocument(source: .server)
            guard typeSnapshot.exists else {
                throw RepositoryError.notFound(resource: .dedicationType, id: id.value)
            }

            let applications = try await firestore.collection("apps")
                .getDocuments(source: .server)
            for application in applications.documents {
                let references = try await application.reference.collection("dedications")
                    .whereField("typeId", isEqualTo: id.value)
                    .limit(to: 1)
                    .getDocuments(source: .server)
                guard references.isEmpty else {
                    throw RepositoryError.conflict(resource: .dedicationType, id: id.value)
                }
                try Task.checkCancellation()
            }

            try await reference(id).delete()
        }
    }

    private func reference(_ id: DedicationTypeID) -> DocumentReference {
        firestore.collection("dedicationTypes").document(id.value)
    }

    private func publishedApplicationReference(_ id: ApplicationID) -> DocumentReference {
        firestore.collection("publishedApps").document(id.value)
    }

    private func publishedDedicationReference(
        _ id: DedicationID,
        applicationId: ApplicationID
    ) -> DocumentReference {
        publishedApplicationReference(applicationId)
            .collection("dedications")
            .document(id.value)
    }

    private func activeReferences(
        to typeID: DedicationTypeID
    ) async throws -> [(application: Application, dedication: Dedication)] {
        let applications = try await firestore.collection("apps").getDocuments(source: .server)
        var references: [(Application, Dedication)] = []
        for applicationSnapshot in applications.documents {
            let applicationID = try ApplicationID(applicationSnapshot.documentID)
            let applicationDocument = try FirestoreRepositorySupport.decode(
                AdministrativeApplicationDocument.self,
                from: applicationSnapshot
            )
            let application = try applicationDocument.domainValue(id: applicationID)
            let dedications = try await applicationSnapshot.reference.collection("dedications")
                .whereField("typeId", isEqualTo: typeID.value)
                .getDocuments(source: .server)
            for dedicationSnapshot in dedications.documents {
                let dedicationID = try DedicationID(dedicationSnapshot.documentID)
                let dedicationDocument = try FirestoreRepositorySupport.decode(
                    AdministrativeDedicationDocument.self,
                    from: dedicationSnapshot
                )
                let dedication = try dedicationDocument.domainValue(
                    id: dedicationID,
                    applicationId: applicationID
                )
                if dedication.isActive {
                    references.append((application, dedication))
                }
            }
            try Task.checkCancellation()
        }
        return references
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
