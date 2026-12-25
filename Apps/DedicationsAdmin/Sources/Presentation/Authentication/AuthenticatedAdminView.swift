import DedicationsAdminPresentation
import DedicationsDomain
import SwiftUI

struct AuthenticatedAdminView: View {
    let session: AuthenticationSession
    @Bindable var viewModel: AuthenticationViewModel
    @State private var applicationsViewModel: ApplicationsListViewModel
    @State private var dashboardViewModel: DashboardViewModel

    init(
        session: AuthenticationSession,
        viewModel: AuthenticationViewModel,
        dependencies: AdminDependencies
    ) {
        self.session = session
        self.viewModel = viewModel
        _applicationsViewModel = State(
            initialValue: ApplicationsListViewModel(
                repository: dependencies.applicationsRepository,
                records: dependencies.dedicationsRepository,
                errorMessageProvider: ApplicationManagementErrorMessage.message(for:)
            )
        )
        _dashboardViewModel = State(
            initialValue: DashboardViewModel(
                applications: dependencies.applicationsRepository,
                types: dependencies.dedicationTypesRepository,
                errorMessageProvider: ApplicationManagementErrorMessage.message(for:)
            )
        )
    }

    var body: some View {
        TabView {
            Tab("tab.dashboard", systemImage: "chart.bar") {
                DashboardView(viewModel: dashboardViewModel)
            }

            Tab("tab.applications", systemImage: "square.grid.2x2") {
                ApplicationsListView(viewModel: applicationsViewModel)
            }

            Tab("tab.dedications", systemImage: "text.document") {
                DedicationsView()
            }

            Tab("tab.types", systemImage: "tag") {
                DedicationTypesView()
            }

            Tab("tab.settings", systemImage: "gearshape") {
                AdminSettingsView(
                    session: session,
                    errorMessage: viewModel.errorMessage,
                    isSubmitting: viewModel.isSubmitting,
                    signOut: signOut
                )
            }
        }
    }

    private func signOut() {
        Task {
            await viewModel.signOut()
        }
    }
}
