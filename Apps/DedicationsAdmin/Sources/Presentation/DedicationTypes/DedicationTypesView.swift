import DedicationsAdminPresentation
import DedicationsDomain
import SwiftUI

struct DedicationTypesView: View {
    let viewModel: DedicationTypesViewModel

    @State private var editorDestination: DedicationTypeEditorDestination?

    var body: some View {
        NavigationStack {
            DedicationTypesContentView(viewModel: viewModel, edit: edit)
                .navigationTitle("types.title")
                .toolbar {
                    ToolbarItem(placement: .primaryAction) {
                        Button("types.add", systemImage: "plus", action: add)
                    }
                    ToolbarItem(placement: .topBarLeading) {
                        EditButton()
                    }
                }
        }
        .sheet(item: $editorDestination) { destination in
            NavigationStack {
                DedicationTypeEditorView(
                    viewModel: viewModel.editorViewModel(type: destination.type),
                    onSaved: reload
                )
            }
        }
        .task {
            await viewModel.load()
        }
    }

    private func add() {
        editorDestination = DedicationTypeEditorDestination(type: nil)
    }

    private func edit(_ type: DedicationType) {
        editorDestination = DedicationTypeEditorDestination(type: type)
    }

    private func reload() {
        Task {
            await viewModel.load()
        }
    }
}

#if DEBUG
    #Preview("Dedication Types") {
        DedicationTypesView(
            viewModel: DedicationTypesViewModel(repository: PreviewDedicationTypesRepository())
        )
    }

    #Preview("Dedication Types — Hebrew, Dark") {
        DedicationTypesView(
            viewModel: DedicationTypesViewModel(repository: PreviewDedicationTypesRepository())
        )
        .environment(\.locale, Locale(identifier: "he"))
        .environment(\.layoutDirection, .rightToLeft)
        .preferredColorScheme(.dark)
    }
#endif
