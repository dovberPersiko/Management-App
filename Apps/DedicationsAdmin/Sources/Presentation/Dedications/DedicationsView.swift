import DedicationsAdminPresentation
import DedicationsDomain
import SwiftUI

struct DedicationsView: View {
    let viewModel: DedicationsViewModel

    @State private var recordToCopy: DedicationRecord?

    var body: some View {
        @Bindable var viewModel = viewModel

        NavigationStack {
            DedicationsContentView(viewModel: viewModel, copy: startCopying)
                .navigationTitle("dedications.title")
                .searchable(text: $viewModel.searchText, prompt: "dedications.search")
                .toolbar {
                    // Also after a failure, so that another application can be chosen.
                    if !viewModel.applications.isEmpty {
                        ToolbarItem(placement: .topBarLeading) {
                            DedicationApplicationMenu(viewModel: viewModel)
                        }
                    }
                    if viewModel.state == .content {
                        ToolbarItemGroup(placement: .primaryAction) {
                            EditButton()
                                .disabled(viewModel.isFiltering)
                            DedicationFilterMenu(viewModel: viewModel)
                            if let id = viewModel.selectedApplicationID {
                                NavigationLink(value: AdminRoute.dedicationEditor(id)) {
                                    Label("dedication.add", systemImage: "plus")
                                }
                            }
                        }
                    }
                }
                .navigationDestination(for: AdminRoute.self, destination: destination(for:))
        }
        .sheet(item: $recordToCopy) { record in
            NavigationStack {
                DedicationCopyView(viewModel: viewModel, record: record)
            }
        }
        .task {
            await viewModel.load()
        }
    }

    @ViewBuilder
    private func destination(for route: AdminRoute) -> some View {
        switch route {
        case let .dedicationEditor(applicationID):
            DedicationEditorView(applicationID: applicationID)
        case .dedicationTrash:
            DedicationTrashView(viewModel: viewModel)
        case .applicationDetails:
            EmptyView()
        }
    }

    private func startCopying(_ record: DedicationRecord) {
        recordToCopy = record
    }
}

#if DEBUG
    #Preview("Dedications") {
        DedicationsView(viewModel: PreviewFixtures.dedicationsViewModel())
    }

    #Preview("Dedications — Hebrew, Dark, Large Text") {
        DedicationsView(viewModel: PreviewFixtures.dedicationsViewModel())
            .environment(\.locale, Locale(identifier: "he"))
            .environment(\.layoutDirection, .rightToLeft)
            .environment(\.dynamicTypeSize, .accessibility3)
            .preferredColorScheme(.dark)
    }
#endif
