import DedicationsDomain

#if DEBUG
    actor PreviewApplicationsRepository: ApplicationsRepository {
        private var values = PreviewFixtures.applications

        func applications() async throws -> [Application] {
            values
        }

        func application(id: ApplicationID) async throws -> Application {
            guard let application = values.first(where: { $0.id == id }) else {
                throw RepositoryError.notFound(resource: .application, id: id.value)
            }
            return application
        }

        func save(_ application: Application) async throws {
            values.removeAll { $0.id == application.id }
            values.append(application)
        }

        func deleteApplication(id: ApplicationID) async throws {
            values.removeAll { $0.id == id }
        }
    }
#endif
