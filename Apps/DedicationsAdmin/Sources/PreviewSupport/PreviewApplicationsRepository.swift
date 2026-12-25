import DedicationsDomain

#if DEBUG
    actor PreviewApplicationsRepository: ApplicationsRepository {
        private var values = PreviewFixtures.applicationSummaries
        private var isOffline: Bool

        /// `isOfflineAtFirst` makes the first read fail as it does without a connection.
        init(isOfflineAtFirst: Bool = false) {
            isOffline = isOfflineAtFirst
        }

        func applicationSummaries() async throws -> [ApplicationSummary] {
            if isOffline {
                isOffline = false
                throw RepositoryError.unavailable
            }
            return values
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
            guard
                !values.contains(where: {
                    $0.application.bundleIdentifier.lowercased()
                        == application.bundleIdentifier.lowercased()
                })
            else {
                throw RepositoryError.conflict(
                    resource: .bundleIdentifier,
                    id: application.bundleIdentifier
                )
            }
            values.append(
                try ApplicationSummary(
                    application: application,
                    dedicationCount: 0
                )
            )
        }

        func save(_ application: Application) async throws {
            let previous = values.first { $0.id == application.id }
            values.removeAll { $0.id == application.id }
            values.append(
                try ApplicationSummary(
                    application: application,
                    dedicationCount: previous?.dedicationCount ?? 0
                )
            )
        }

        func deleteApplication(id: ApplicationID) async throws {
            values.removeAll { $0.id == id }
        }
    }
#endif
