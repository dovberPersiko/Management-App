#if DEBUG
    import DedicationsAdminPresentation
    import DedicationsDomain
    import Foundation

    /// Lets UI tests run the app on sample data, without a backend.
    ///
    /// The `-UITestSignedIn` launch argument turns this on: `YES` starts with a signed-in
    /// administrator and `NO` at the sign-in screen. `-UITestOffline YES` makes the first read
    /// of the applications fail as it does without a connection, and
    /// `-UITestRestoreOffline YES` does the same for restoring the session.
    enum UITestScenario {
        static var isEnabled: Bool {
            UserDefaults.standard.object(forKey: "UITestSignedIn") != nil
        }

        /// Sample data. No section reads dedication records yet, so those stay as given.
        static func sampleDependencies(
            records: any DedicationRecordsRepository
        ) -> AdminDependencies {
            AdminDependencies(
                applicationsRepository: PreviewApplicationsRepository(
                    isOfflineAtFirst: UserDefaults.standard.bool(forKey: "UITestOffline")),
                dedicationsRepository: records,
                dedicationTypesRepository: PreviewDedicationTypesRepository(),
                authenticationRepository: UITestAuthenticationRepository(
                    isSignedIn: UserDefaults.standard.bool(forKey: "UITestSignedIn"),
                    isOfflineAtFirst: UserDefaults.standard.bool(forKey: "UITestRestoreOffline"))
            )
        }
    }
#endif
