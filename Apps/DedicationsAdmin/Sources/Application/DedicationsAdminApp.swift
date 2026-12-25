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
            #if DEBUG
                .preferredColorScheme(UITestAppearance.colorScheme)
            #endif
        }
    }

    private static var backendEnvironment: FirebaseBackendEnvironment {
        .resolve(buildKind: buildKind, processEnvironment: ProcessInfo.processInfo.environment)
    }

    private static var buildKind: AdminBuildKind {
        #if DEBUG
            .debug
        #elseif STAGING
            .staging
        #else
            .production
        #endif
    }
}
