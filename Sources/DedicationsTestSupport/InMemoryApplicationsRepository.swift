import DedicationsDomain

/// Actor-backed applications repository for tests, previews, and local development.
public actor InMemoryApplicationsRepository: ApplicationsRepository {
    private var storage: [ApplicationID: ApplicationSummary]

    /// Creates a repository seeded with applications.
    public init(applications: [Application] = []) throws {
        var storage: [ApplicationID: ApplicationSummary] = [:]
        for application in applications {
            let summary = try ApplicationSummary(
                application: application,
                activeDedicationCount: 0,
                featuredDedicationCount: 0
            )
            guard storage.updateValue(summary, forKey: application.id) == nil else {
                throw RepositoryError.conflict(
                    resource: .application,
                    id: application.id.value
                )
            }
        }
        self.storage = storage
    }

    /// Creates a repository seeded with application summaries.
    public init(summaries: [ApplicationSummary]) throws {
        var storage: [ApplicationID: ApplicationSummary] = [:]
        for summary in summaries {
            guard storage.updateValue(summary, forKey: summary.id) == nil else {
                throw RepositoryError.conflict(
                    resource: .application,
                    id: summary.id.value
                )
            }
        }
        self.storage = storage
    }

    /// Returns application summaries in stable identifier order.
    public func applicationSummaries() async throws -> [ApplicationSummary] {
        storage.values.sorted { $0.id.value < $1.id.value }
    }

    /// Returns seeded and subsequently saved applications in stable identifier order.
    public func applications() async throws -> [Application] {
        try await applicationSummaries().map(\.application)
    }

    /// Returns one application or throws when it does not exist.
    public func application(id: ApplicationID) async throws -> Application {
        guard let summary = storage[id] else {
            throw RepositoryError.notFound(resource: .application, id: id.value)
        }
        return summary.application
    }

    /// Creates an application only when its identifier is unused.
    public func create(_ application: Application) async throws {
        guard storage[application.id] == nil else {
            throw RepositoryError.conflict(resource: .application, id: application.id.value)
        }
        storage[application.id] = try ApplicationSummary(
            application: application,
            activeDedicationCount: 0,
            featuredDedicationCount: 0
        )
    }

    /// Creates or replaces an in-memory application.
    public func save(_ application: Application) async throws {
        let previous = storage[application.id]
        storage[application.id] = try ApplicationSummary(
            application: application,
            activeDedicationCount: previous?.activeDedicationCount ?? 0,
            featuredDedicationCount: previous?.featuredDedicationCount ?? 0
        )
    }

    /// Deletes an in-memory application or throws when it does not exist.
    public func deleteApplication(id: ApplicationID) async throws {
        guard storage.removeValue(forKey: id) != nil else {
            throw RepositoryError.notFound(resource: .application, id: id.value)
        }
    }
}
