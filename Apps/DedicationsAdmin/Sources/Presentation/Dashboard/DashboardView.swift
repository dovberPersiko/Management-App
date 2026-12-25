import DedicationsAdminPresentation
import SwiftUI

struct DashboardView: View {
    let viewModel: DashboardViewModel

    var body: some View {
        NavigationStack {
            DashboardContentView(state: viewModel.state, retry: retry)
                .navigationTitle("dashboard.title")
        }
        .task {
            await viewModel.load()
        }
    }

    private func retry() {
        Task {
            await viewModel.load()
        }
    }
}

#if DEBUG
    #Preview("Dashboard") {
        DashboardView(
            viewModel: DashboardViewModel(
                applications: PreviewApplicationsRepository(),
                types: PreviewDedicationTypesRepository(),
                errorMessageProvider: ApplicationManagementErrorMessage.message(for:)
            )
        )
    }

    #Preview("Dashboard — Offline, Hebrew") {
        DashboardView(
            viewModel: DashboardViewModel(
                applications: PreviewApplicationsRepository(isOfflineAtFirst: true),
                types: PreviewDedicationTypesRepository(),
                errorMessageProvider: ApplicationManagementErrorMessage.message(for:)
            )
        )
        .environment(\.locale, Locale(identifier: "he"))
        .environment(\.layoutDirection, .rightToLeft)
    }
#endif
