#if DEBUG
    import DedicationsAdminPresentation
    import DedicationsDomain
    import Foundation

    /// Lets UI tests open the signed-in app on sample data, without a backend, with the
    /// `-UITestSignedIn YES` launch argument. `-UITestOffline YES` makes the first read fail
    /// as it does without a connection.
    enum UITestScenario {
        static var isSignedIn: Bool {
            UserDefaults.standard.bool(forKey: "UITestSignedIn")
        }

        /// Sample data with a signed-in administrator. No section reads dedication records
        /// yet, so those stay as given.
        static func sampleDependencies(
            records: any DedicationRecordsRepository
        ) -> AdminDependencies {
            AdminDependencies(
                applicationsRepository: PreviewApplicationsRepository(
                    isOfflineAtFirst: UserDefaults.standard.bool(forKey: "UITestOffline")),
                dedicationsRepository: records,
                dedicationTypesRepository: PreviewDedicationTypesRepository(),
                authenticationRepository: PreviewAuthenticationRepository(isSignedIn: true)
            )
        }
    }
#endif
