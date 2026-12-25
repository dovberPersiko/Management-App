import DedicationsAdminPresentation
import SwiftUI

struct AdminRootView: View {
    @State private var viewModel: AuthenticationViewModel
    private let dependencies: AdminDependencies

    init(viewModel: AuthenticationViewModel, dependencies: AdminDependencies) {
        _viewModel = State(initialValue: viewModel)
        self.dependencies = dependencies
    }

    var body: some View {
        Group {
            if viewModel.isRestoring {
                AdminLoadingStateView(title: "auth.restoring")
            } else if let session = viewModel.session {
                AuthenticatedAdminView(
                    session: session,
                    viewModel: viewModel,
                    dependencies: dependencies
                )
            } else if viewModel.isRestoreOffline {
                AdminOfflineStateView(retry: retryRestoring)
            } else {
                AdminSignInView(viewModel: viewModel)
            }
        }
        .task {
            await viewModel.restoreSession()
        }
        .task {
            await viewModel.observeAuthenticationState()
        }
    }

    private func retryRestoring() {
        Task {
            await viewModel.restoreSession()
        }
    }
}
