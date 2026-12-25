import DedicationsDomain

/// Lists one application and refuses to delete it, as when a dedication was added meanwhile.
actor RefusingApplicationsRepository: ApplicationsRepository {
    private let summary: ApplicationSummary

    init(summary: ApplicationSummary) {
        self.summary = summary
    }

    func applicationSummaries() async throws -> [ApplicationSummary] {
        [summary]
    }

    func applications() async throws -> [Application] {
        [summary.application]
    }

    func application(id: ApplicationID) async throws -> Application {
        summary.application
    }

    func create(_ application: Application) async throws {}

    func save(_ application: Application) async throws {}

    func deleteApplication(id: ApplicationID) async throws {
        throw RepositoryError.conflict(resource: .application, id: id.value)
    }
}
