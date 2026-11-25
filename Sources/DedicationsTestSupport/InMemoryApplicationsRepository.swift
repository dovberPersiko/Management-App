import DedicationsDomain

/// Actor-backed applications repository for tests, previews, and local development.
public actor InMemoryApplicationsRepository: ApplicationsRepository {
    private var storage: [ApplicationID: Application]

    /// Creates a repository seeded with applications.
    public init(applications: [Application] = []) throws {
        var storage: [ApplicationID: Application] = [:]
        for application in applications {
            guard storage.updateValue(application, forKey: application.id) == nil else {
                throw RepositoryError.conflict(
                    resource: .application,
                    id: application.id.value
                )
            }
        }
        self.storage = storage
    }

    /// Returns seeded and subsequently saved applications in stable identifier order.
    public func applications() async throws -> [Application] {
        storage.values.sorted { $0.id.value < $1.id.value }
    }

    /// Returns one application or throws when it does not exist.
    public func application(id: ApplicationID) async throws -> Application {
        guard let application = storage[id] else {
            throw RepositoryError.notFound(resource: .application, id: id.value)
        }
        return application
    }

    /// Creates or replaces an in-memory application.
    public func save(_ application: Application) async throws {
        storage[application.id] = application
    }

    /// Deletes an in-memory application or throws when it does not exist.
    public func deleteApplication(id: ApplicationID) async throws {
        guard storage.removeValue(forKey: id) != nil else {
            throw RepositoryError.notFound(resource: .application, id: id.value)
        }
    }
}
