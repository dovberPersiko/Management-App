import DedicationsDomain
@preconcurrency import FirebaseFirestore

/// Firestore-backed administrative application storage.
public final class FirebaseApplicationsRepository: ApplicationsRepository, @unchecked Sendable {
    private let firestore: Firestore

    /// Creates a repository after Firebase has been configured.
    public init(firestore: Firestore = Firestore.firestore()) {
        self.firestore = firestore
    }

    /// Fetches all applications and their denormalized dedication counts in one query.
    public func applicationSummaries() async throws -> [ApplicationSummary] {
        try await FirestoreRepositorySupport.perform {
            let snapshot = try await applicationsQuery().getDocuments(source: .server)
            return try snapshot.documents.map(applicationSummary(from:))
        }
    }

    /// Fetches all administrative applications from the server.
    public func applications() async throws -> [Application] {
        try await applicationSummaries().map(\.application)
    }

    /// Fetches one administrative application from the server.
    public func application(id: ApplicationID) async throws -> Application {
        try await FirestoreRepositorySupport.perform {
            let snapshot = try await applicationReference(id).getDocument(source: .server)
            guard snapshot.exists else {
                throw RepositoryError.notFound(resource: .application, id: id.value)
            }
            return try application(from: snapshot)
        }
    }

    /// Creates an application transactionally without overwriting an existing identifier.
    public func create(_ application: Application) async throws {
        try await FirestoreRepositorySupport.perform {
            let reference = applicationReference(application.id)
            let result = try await firestore.runTransaction { transaction, errorPointer in
                do {
                    let snapshot = try transaction.getDocument(reference)
                    guard !snapshot.exists else {
                        return false
                    }

                    transaction.setData(
                        FirestoreDocumentData.administrativeApplication(
                            application,
                            createdAt: FieldValue.serverTimestamp(),
                            activeDedicationCount: 0,
                            featuredDedicationCount: 0
                        ),
                        forDocument: reference
                    )
                    if application.isActive {
                        transaction.setData(
                            FirestoreDocumentData.publishedApplication(application),
                            forDocument: self.publishedApplicationReference(application.id)
                        )
                    }
                    return true
                } catch {
                    errorPointer?.pointee = error as NSError
                    return nil
                }
            }

            guard result as? Bool == true else {
                throw RepositoryError.conflict(
                    resource: .application,
                    id: application.id.value
                )
            }
        }
    }

    /// Creates or updates an application and its public visibility gate atomically.
    public func save(_ application: Application) async throws {
        try await FirestoreRepositorySupport.perform {
            let reference = applicationReference(application.id)
            let snapshot = try await reference.getDocument(source: .server)
            let createdAt = try FirestoreRepositorySupport.creationTimestamp(from: snapshot)
            if snapshot.exists {
                let existing = try self.application(from: snapshot)
                if existing.supportedLanguages != application.supportedLanguages
                    || existing.defaultLanguage != application.defaultLanguage
                {
                    let dedications = try await reference.collection("dedications")
                        .getDocuments(source: .server)
                    for dedicationSnapshot in dedications.documents {
                        let dedicationID = try DedicationID(dedicationSnapshot.documentID)
                        let document = try FirestoreRepositorySupport.decode(
                            AdministrativeDedicationDocument.self,
                            from: dedicationSnapshot
                        )
                        let dedication = try document.domainValue(
                            id: dedicationID,
                            applicationId: application.id
                        )
                        try application.validate(dedication: dedication)
                    }
                }
            }
            let batch = firestore.batch()
            if snapshot.exists {
                batch.updateData(
                    FirestoreDocumentData.administrativeApplicationUpdate(application),
                    forDocument: reference
                )
            } else {
                batch.setData(
                    FirestoreDocumentData.administrativeApplication(
                        application,
                        createdAt: createdAt,
                        activeDedicationCount: 0,
                        featuredDedicationCount: 0
                    ),
                    forDocument: reference
                )
            }

            let publicReference = publishedApplicationReference(application.id)
            if application.isActive {
                batch.setData(
                    FirestoreDocumentData.publishedApplication(application),
                    forDocument: publicReference
                )
            } else {
                batch.deleteDocument(publicReference)
            }
            try await batch.commit()
        }
    }

    /// Deletes an application after verifying that it owns no dedications.
    public func deleteApplication(id: ApplicationID) async throws {
        try await FirestoreRepositorySupport.perform {
            let reference = applicationReference(id)
            let snapshot = try await reference.getDocument(source: .server)
            guard snapshot.exists else {
                throw RepositoryError.notFound(resource: .application, id: id.value)
            }

            let dedicationSnapshot = try await reference.collection("dedications")
                .limit(to: 1)
                .getDocuments(source: .server)
            guard dedicationSnapshot.isEmpty else {
                throw RepositoryError.conflict(resource: .application, id: id.value)
            }

            let batch = firestore.batch()
            batch.deleteDocument(reference)
            batch.deleteDocument(publishedApplicationReference(id))
            try await batch.commit()
        }
    }

    private func applicationReference(_ id: ApplicationID) -> DocumentReference {
        firestore.collection("apps").document(id.value)
    }

    private func applicationsQuery() -> Query {
        firestore.collection("apps")
            .order(by: "name")
            .order(by: FieldPath.documentID())
    }

    private func publishedApplicationReference(_ id: ApplicationID) -> DocumentReference {
        firestore.collection("publishedApps").document(id.value)
    }

    private func application(from snapshot: DocumentSnapshot) throws -> Application {
        let id = try ApplicationID(snapshot.documentID)
        let document = try FirestoreRepositorySupport.decode(
            AdministrativeApplicationDocument.self,
            from: snapshot
        )
        return try document.domainValue(id: id)
    }

    private func applicationSummary(from snapshot: DocumentSnapshot) throws -> ApplicationSummary {
        let id = try ApplicationID(snapshot.documentID)
        let document = try FirestoreRepositorySupport.decode(
            AdministrativeApplicationDocument.self,
            from: snapshot
        )
        return try document.summaryValue(id: id)
    }
}
