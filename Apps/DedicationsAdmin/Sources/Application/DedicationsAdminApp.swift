import DedicationsAdminPresentation
import DedicationsData
import SwiftUI

@main
struct DedicationsAdminApp: App {
    @State private var authenticationViewModel: AuthenticationViewModel

    init() {
        let environment: FirebaseBackendEnvironment
        #if DEBUG
            if ProcessInfo.processInfo.environment["DEDICATIONS_USE_CONFIGURED_FIREBASE"] == "1" {
                environment = .configuredProject
            } else {
                environment = .emulators()
            }
        #else
            environment = .configuredProject
        #endif
        FirebaseBootstrap.configure(environment: environment)
        _authenticationViewModel = State(
            initialValue: AuthenticationViewModel(
                repository: FirebaseAuthenticationRepository()
            )
        )
    }

    var body: some Scene {
        WindowGroup {
            AdminRootView(viewModel: authenticationViewModel)
        }
    }
}
