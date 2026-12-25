import DedicationsAdminPresentation
import SwiftUI

struct DashboardContentView: View {
    let state: DashboardViewModel.State
    let load: () async -> Void

    var body: some View {
        switch state {
        case .loading:
            AdminLoadingStateView(title: "dashboard.loading")
        case .empty:
            AdminEmptyStateView(
                title: "dashboard.empty.title",
                systemImage: "chart.bar",
                description: "dashboard.empty.description"
            )
        case let .content(summary):
            List {
                LabeledContent("dashboard.applications") {
                    Text(summary.applicationCount, format: .number)
                }
                LabeledContent("dashboard.activeApplications") {
                    Text(summary.activeApplicationCount, format: .number)
                }
                LabeledContent("dashboard.dedications") {
                    Text(summary.dedicationCount, format: .number)
                }
                LabeledContent("dashboard.types") {
                    Text(summary.typeCount, format: .number)
                }
            }
            .refreshable {
                await load()
            }
        case .offline:
            AdminOfflineStateView(retry: retry)
        case let .failure(message):
            AdminErrorStateView(message: message, retry: retry)
        }
    }

    private func retry() {
        Task {
            await load()
        }
    }
}
