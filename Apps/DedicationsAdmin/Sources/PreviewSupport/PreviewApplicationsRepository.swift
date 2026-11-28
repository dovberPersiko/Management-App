import DedicationsDomain

#if DEBUG
    actor PreviewApplicationsRepository: ApplicationsRepository {
        private var values = PreviewFixtures.applicationSummaries

        func applicationSummaries() async throws -> [ApplicationSummary] {
            values
        }

        func applications() async throws -> [Application] {
            values.map(\.application)
        }

        func application(id: ApplicationID) async throws -> Application {
            guard let summary = values.first(where: { $0.id == id }) else {
                throw RepositoryError.notFound(resource: .application, id: id.value)
            }
            return summary.application
        }

        func create(_ application: Application) async throws {
            guard !values.contains(where: { $0.id == application.id }) else {
                throw RepositoryError.conflict(
                    resource: .application,
                    id: application.id.value
                )
            }
            values.append(
                try ApplicationSummary(
                    application: application,
                    activeDedicationCount: 0,
                    featuredDedicationCount: 0
                )
            )
        }

        func save(_ application: Application) async throws {
            let previous = values.first { $0.id == application.id }
            values.removeAll { $0.id == application.id }
            values.append(
                try ApplicationSummary(
                    application: application,
                    activeDedicationCount: previous?.activeDedicationCount ?? 0,
                    featuredDedicationCount: previous?.featuredDedicationCount ?? 0
                )
            )
        }

        func deleteApplication(id: ApplicationID) async throws {
            values.removeAll { $0.id == id }
        }
    }
#endif
