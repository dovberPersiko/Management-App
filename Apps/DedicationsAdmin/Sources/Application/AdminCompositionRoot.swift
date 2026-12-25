import DedicationsAdminPresentation
import DedicationsData
import DedicationsDomain

/// Owns concrete dependencies and constructs root view models for the admin app.
@MainActor
struct AdminCompositionRoot {
    let dependencies: AdminDependencies
    let authenticationViewModel: AuthenticationViewModel

    init(environment: FirebaseBackendEnvironment) {
        FirebaseBootstrap.configure(environment: environment)

        let records = FirebaseDedicationRecordsRepository()
        #if DEBUG
            dependencies =
                UITestScenario.isSignedIn
                ? UITestScenario.sampleDependencies(records: records)
                : Self.firebaseDependencies(records: records)
        #else
            dependencies = Self.firebaseDependencies(records: records)
        #endif
        authenticationViewModel = AuthenticationViewModel(
            repository: dependencies.authenticationRepository,
            errorMessageProvider: AdminAuthenticationErrorMessage.message(for:)
        )
    }

    private static func firebaseDependencies(
        records: any DedicationRecordsRepository
    ) -> AdminDependencies {
        AdminDependencies(
            applicationsRepository: FirebaseApplicationsRepository(),
            dedicationsRepository: records,
            dedicationTypesRepository: FirebaseDedicationTypesRepository(),
            authenticationRepository: FirebaseAuthenticationRepository()
        )
    }
}
