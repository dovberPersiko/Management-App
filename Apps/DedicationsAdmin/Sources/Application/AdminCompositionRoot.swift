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

        #if DEBUG
            dependencies =
                UITestScenario.isEnabled
                ? UITestScenario.sampleDependencies() : Self.firebaseDependencies()
        #else
            dependencies = Self.firebaseDependencies()
        #endif
        authenticationViewModel = AuthenticationViewModel(
            repository: dependencies.authenticationRepository,
            errorMessageProvider: AdminAuthenticationErrorMessage.message(for:)
        )
    }

    private static func firebaseDependencies() -> AdminDependencies {
        AdminDependencies(
            applicationsRepository: FirebaseApplicationsRepository(),
            dedicationsRepository: FirebaseDedicationRecordsRepository(),
            dedicationTypesRepository: FirebaseDedicationTypesRepository(),
            authenticationRepository: FirebaseAuthenticationRepository()
        )
    }
}
