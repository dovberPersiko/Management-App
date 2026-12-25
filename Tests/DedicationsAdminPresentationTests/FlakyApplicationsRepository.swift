import DedicationsDomain

/// Fails the first read of the summaries and answers from then on.
actor FlakyApplicationsRepository: ApplicationsRepository {
    private var failure: RepositoryError?
    private let summaries: [ApplicationSummary]

    init(failure: RepositoryError, summaries: [ApplicationSummary]) {
        self.failure = failure
        self.summaries = summaries
    }

    func applicationSummaries() async throws -> [ApplicationSummary] {
        if let failure {
            self.failure = nil
            throw failure
        }
        return summaries
    }

    func applications() async throws -> [Application] {
        try await applicationSummaries().map(\.application)
    }

    func application(id: ApplicationID) async throws -> Application {
        throw RepositoryError.notFound(resource: .application, id: id.value)
    }

    func create(_ application: Application) async throws {}

    func save(_ application: Application) async throws {}

    func deleteApplication(id: ApplicationID) async throws {}
}
