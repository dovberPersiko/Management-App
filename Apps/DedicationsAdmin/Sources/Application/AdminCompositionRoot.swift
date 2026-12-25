import DedicationsAdminPresentation
import DedicationsData

/// Owns concrete dependencies and constructs root view models for the admin app.
@MainActor
struct AdminCompositionRoot {
    let dependencies: AdminDependencies
    let authenticationViewModel: AuthenticationViewModel

    init(environment: FirebaseBackendEnvironment) {
        FirebaseBootstrap.configure(environment: environment)

        let authenticationRepository = FirebaseAuthenticationRepository()
        dependencies = AdminDependencies(
            applicationsRepository: FirebaseApplicationsRepository(),
            dedicationsRepository: FirebaseDedicationRecordsRepository(),
            dedicationTypesRepository: FirebaseDedicationTypesRepository(),
            authenticationRepository: authenticationRepository
        )
        authenticationViewModel = AuthenticationViewModel(
            repository: authenticationRepository,
            errorMessageProvider: AdminAuthenticationErrorMessage.message(for:)
        )
    }
}
