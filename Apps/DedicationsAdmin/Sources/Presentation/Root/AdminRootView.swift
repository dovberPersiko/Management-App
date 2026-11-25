import DedicationsAdminPresentation
import SwiftUI

struct AdminRootView: View {
    @State private var viewModel: AuthenticationViewModel

    init(viewModel: AuthenticationViewModel) {
        _viewModel = State(initialValue: viewModel)
    }

    var body: some View {
        Group {
            if viewModel.isRestoring {
                ProgressView("Restoring session…")
            } else if let session = viewModel.session {
                AuthenticatedAdminView(session: session, viewModel: viewModel)
            } else {
                AdminSignInView(viewModel: viewModel)
            }
        }
        .task {
            await viewModel.restoreSession()
        }
    }
}
