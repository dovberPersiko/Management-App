import DedicationsAdminPresentation
import DedicationsDomain
import SwiftUI

struct DedicationsView: View {
    let viewModel: DedicationsViewModel

    @State private var recordToCopy: DedicationRecord?
    @State private var editorDestination: DedicationEditorDestination?

    var body: some View {
        @Bindable var viewModel = viewModel

        NavigationStack {
            DedicationsContentView(viewModel: viewModel, copy: startCopying, edit: startEditing)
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
                            Button("dedication.add", systemImage: "plus", action: startAdding)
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
        .sheet(item: $editorDestination, onDismiss: reload) { destination in
            NavigationStack {
                DedicationEditorView(
                    viewModel: viewModel.editorViewModel(
                        for: destination.application,
                        record: destination.record
                    )
                )
            }
        }
        .task {
            await viewModel.load()
        }
    }

    @ViewBuilder
    private func destination(for route: AdminRoute) -> some View {
        switch route {
        case .dedicationTrash:
            DedicationTrashView(viewModel: viewModel)
        case .applicationDetails:
            EmptyView()
        }
    }

    private func startCopying(_ record: DedicationRecord) {
        recordToCopy = record
    }

    private func startAdding() {
        if let application = viewModel.selectedApplication {
            editorDestination = DedicationEditorDestination(application: application, record: nil)
        }
    }

    private func startEditing(_ record: DedicationRecord) {
        if let application = viewModel.selectedApplication {
            editorDestination = DedicationEditorDestination(
                application: application, record: record)
        }
    }

    private func reload() {
        Task {
            await viewModel.load()
        }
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
