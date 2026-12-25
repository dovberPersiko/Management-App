import DedicationsDomain
@preconcurrency import FirebaseFirestore

/// Firestore-backed administrative application storage.
///
/// Each change writes the application, its bundle identifier reservation and its public document
/// in one transaction.
public final class FirebaseApplicationsRepository: ApplicationsObserving, @unchecked Sendable {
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

    /// Fetches all applications with their dedication counts in one query.
    public func applicationSummaries() async throws -> [ApplicationSummary] {
        try await FirestoreRepositorySupport.perform {
            let snapshot = try await applicationsQuery().getDocuments(source: .server)
            return try snapshot.documents.map { try Self.summary(from: $0) }
        }
    }

    /// Fetches all administrative applications from the server.
    public func applications() async throws -> [Application] {
        try await applicationSummaries().map(\.application)
    }

    /// Fetches one administrative application from the server.
    public func application(id: ApplicationID) async throws -> Application {
        try await FirestoreRepositorySupport.perform {
            let snapshot = try await firestore.applicationDocument(id)
                .getDocument(source: .server)
            guard snapshot.exists else {
                throw RepositoryError.notFound(resource: .application, id: id.value)
            }
            return try Self.summary(from: snapshot).application
        }
    }

    /// Creates an application without overwriting an existing identifier.
    public func create(_ application: Application) async throws {
        try await write(application, replacing: false)
    }

    /// Creates or replaces an application with the same stable identifier.
    public func save(_ application: Application) async throws {
        try await write(application, replacing: true)
    }

    /// Deletes an application that owns no dedications.
    public func deleteApplication(id: ApplicationID) async throws {
        try await FirestoreRepositorySupport.perform {
            let firestore = self.firestore
            try await firestore.performTransaction { transaction in
                let reference = firestore.applicationDocument(id)
                let snapshot = try transaction.getDocument(reference)
                guard snapshot.exists else {
                    throw RepositoryError.notFound(resource: .application, id: id.value)
                }
                let summary = try Self.summary(from: snapshot)
                guard summary.dedicationCount == 0 else {
                    throw RepositoryError.conflict(resource: .application, id: id.value)
                }
                transaction.deleteDocument(reference)
                transaction.deleteDocument(
                    firestore.bundleReservation(summary.application.bundleIdentifier))
                transaction.deleteDocument(firestore.publishedApplicationDocument(id))
            }
        }
    }

    /// Emits the summaries now and after each change.
    public func applicationSummaryChanges() async
        -> AsyncThrowingStream<[ApplicationSummary], any Error>
    {
        listeners.changes(of: applicationsQuery()) { snapshot in
            try snapshot.documents.map { try Self.summary(from: $0) }
        }
    }

    private func write(_ application: Application, replacing: Bool) async throws {
        try await FirestoreRepositorySupport.perform {
            let firestore = self.firestore
            try await firestore.performTransaction { transaction in
                let id = application.id
                let conflict = RepositoryError.conflict(resource: .application, id: id.value)
                let reference = firestore.applicationDocument(id)
                let snapshot = try transaction.getDocument(reference)
                guard replacing || !snapshot.exists else {
                    throw conflict
                }
                let existing = snapshot.exists ? try Self.summary(from: snapshot) : nil
                // Stored texts would lose their fallback.
                if let existing, existing.dedicationCount > 0,
                    existing.application.defaultLanguage != application.defaultLanguage
                {
                    throw conflict
                }

                let previousBundle = existing?.application.bundleIdentifier.lowercased()
                let movesReservation = previousBundle != application.bundleIdentifier.lowercased()
                let reservation = firestore.bundleReservation(application.bundleIdentifier)
                if movesReservation, try transaction.getDocument(reservation).exists {
                    throw RepositoryError.conflict(
                        resource: .bundleIdentifier, id: application.bundleIdentifier)
                }

                var data = FirestoreDocumentData.application(application)
                data["updatedAt"] = FieldValue.serverTimestamp()
                if snapshot.exists {
                    transaction.updateData(data, forDocument: reference)
                } else {
                    data["createdAt"] = FieldValue.serverTimestamp()
                    data["dedicationCount"] = 0
                    transaction.setData(data, forDocument: reference)
                }
                if movesReservation {
                    transaction.setData(["appId": id.value], forDocument: reservation)
                    if let previousBundle {
                        transaction.deleteDocument(firestore.bundleReservation(previousBundle))
                    }
                }

                let publicReference = firestore.publishedApplicationDocument(id)
                if application.isActive {
                    transaction.setData(
                        FirestoreDocumentData.publishedApplication(application),
                        forDocument: publicReference
                    )
                } else {
                    transaction.deleteDocument(publicReference)
                }
            }
        }
    }

    private func applicationsQuery() -> Query {
        firestore.applicationCollection
            .order(by: "name")
            .order(by: FieldPath.documentID())
    }

    static func summary(from snapshot: DocumentSnapshot) throws -> ApplicationSummary {
        try FirestoreRepositorySupport.stored(snapshot) {
            let id = try ApplicationID(snapshot.documentID)
            return try FirestoreRepositorySupport.decode(
                AdministrativeApplicationDocument.self,
                from: snapshot
            )
            .summaryValue(id: id)
        }
    }
}
