import DedicationsAdminPresentation
import DedicationsDomain
import SwiftUI

struct ApplicationsListContentView: View {
    @Bindable var viewModel: ApplicationsListViewModel
    let addApplication: () -> Void
    let editApplication: (Application) -> Void
    let toggleActive: (ApplicationID) -> Void

    var body: some View {
        switch viewModel.state {
        case .loading:
            AdminLoadingStateView(title: "applications.loading")
        case .empty:
            AdminEmptyStateView(
                title: "applications.empty.title",
                systemImage: "square.grid.2x2",
                description: "applications.empty.description",
                actionTitle: "applications.add",
                action: addApplication
            )
        case .content:
            if viewModel.visibleSummaries.isEmpty {
                ContentUnavailableView.search
            } else {
                applicationsList
            }
        case .offline:
            AdminOfflineStateView(retry: retry)
        case let .failure(message):
            AdminErrorStateView(message: message, retry: retry)
        }
    }

    private var applicationsList: some View {
        List {
            if let actionErrorMessage = viewModel.actionErrorMessage {
                Section {
                    Label(actionErrorMessage, systemImage: "exclamationmark.triangle.fill")
                        .foregroundStyle(.red)
                        .accessibilityLabel(actionErrorMessage)
                }
            }

            ForEach(viewModel.visibleSummaries) { summary in
                NavigationLink(value: AdminRoute.applicationDetails(summary.id)) {
                    ApplicationRowView(summary: summary)
                }
                .swipeActions(edge: .leading) {
                    Button(
                        summary.application.isActive
                            ? "applications.deactivate" : "applications.activate",
                        systemImage: summary.application.isActive ? "pause" : "play",
                        action: { toggleActive(summary.id) }
                    )
                    .tint(summary.application.isActive ? .orange : .green)
                }
                .swipeActions(edge: .trailing) {
                    Button(
                        "common.edit",
                        systemImage: "pencil",
                        action: { editApplication(summary.application) }
                    )
                    .tint(.blue)
                }
            }
        }
        .refreshable {
            await viewModel.load()
        }
    }

    private func retry() {
        Task {
            await viewModel.load()
        }
    }
}
