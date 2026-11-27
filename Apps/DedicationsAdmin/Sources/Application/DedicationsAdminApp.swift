import DedicationsAdminPresentation
import DedicationsData
import SwiftUI

@main
struct DedicationsAdminApp: App {
    @State private var compositionRoot: AdminCompositionRoot

    init() {
        _compositionRoot = State(
            initialValue: AdminCompositionRoot(environment: Self.backendEnvironment)
        )
    }

    var body: some Scene {
        WindowGroup {
            AdminRootView(
                viewModel: compositionRoot.authenticationViewModel,
                dependencies: compositionRoot.dependencies
            )
        }
    }

    private static var backendEnvironment: FirebaseBackendEnvironment {
        #if DEBUG
            if ProcessInfo.processInfo.environment["DEDICATIONS_USE_CONFIGURED_FIREBASE"] == "1" {
                return .configuredProject
            }
            return .emulators()
        #else
            return .configuredProject
        #endif
    }
}
