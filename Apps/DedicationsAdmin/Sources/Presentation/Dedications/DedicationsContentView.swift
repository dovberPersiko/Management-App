import DedicationsAdminPresentation
import DedicationsDomain
import SwiftUI

struct DedicationsContentView: View {
    let viewModel: DedicationsViewModel
    let copy: (DedicationRecord) -> Void
    let edit: (DedicationRecord) -> Void

    var body: some View {
        switch viewModel.state {
        case .loading:
            AdminLoadingStateView(title: "dedications.loading")
        case .noApplications:
            AdminEmptyStateView(
                title: "dedications.noApplications.title",
                systemImage: "square.grid.2x2",
                description: "dedications.noApplications.description"
            )
        case .content:
            DedicationsListView(viewModel: viewModel, copy: copy, edit: edit)
        case .offline:
            AdminOfflineStateView(retry: retry)
        case let .failure(message):
            AdminErrorStateView(message: message, retry: retry)
        }
    }

    private func retry() {
        Task {
            await viewModel.load()
        }
    }
}
