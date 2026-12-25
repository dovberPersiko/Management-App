import DedicationsAdminPresentation
import DedicationsDomain
import SwiftUI

struct DedicationEditorView: View {
    @State private var viewModel: DedicationEditorViewModel
    @State private var isConfirmingDiscard = false

    @Environment(\.dismiss) private var dismiss

    init(viewModel: DedicationEditorViewModel) {
        _viewModel = State(initialValue: viewModel)
    }

    var body: some View {
        Form {
            if viewModel.isStale {
                Section {
                    Label("dedication.stale", systemImage: "exclamationmark.triangle.fill")
                        .foregroundStyle(.red)
                    Button("dedication.reload", systemImage: "arrow.clockwise", action: reload)
                }
            } else if let errorMessage = viewModel.errorMessage {
                Section {
                    Label(errorMessage, systemImage: "exclamationmark.triangle.fill")
                        .foregroundStyle(.red)
                        .accessibilityLabel(errorMessage)
                    if viewModel.types.isEmpty {
                        Button("state.retry", systemImage: "arrow.clockwise", action: load)
                    }
                }
            }

            DedicationTextSection(viewModel: viewModel)
            DedicationDisplaySection(viewModel: viewModel)
            DedicationScheduleSection(viewModel: viewModel)
            Section {
                NavigationLink {
                    DedicationPreviewView(viewModel: viewModel)
                } label: {
                    Label("preview.open", systemImage: "eye")
                }
            }
            DedicationActionsSection(viewModel: viewModel, close: dismiss.callAsFunction)
        }
        .disabled(viewModel.isWorking)
        .navigationTitle(
            viewModel.record == nil
                ? Text("dedication.editor.new.title") : Text("dedication.editor.title")
        )
        .navigationBarTitleDisplayMode(.inline)
        .interactiveDismissDisabled(viewModel.hasUnsavedChanges || viewModel.isWorking)
        .toolbar {
            ToolbarItem(placement: .cancellationAction) {
                Button("common.cancel", action: cancel)
                    .disabled(viewModel.isWorking)
                    .confirmationDialog(
                        "dedication.discard.title",
                        isPresented: $isConfirmingDiscard,
                        titleVisibility: .visible
                    ) {
                        Button(
                            "dedication.discard.confirm",
                            role: .destructive,
                            action: dismiss.callAsFunction
                        )
                    }
            }
            ToolbarItem(placement: .confirmationAction) {
                Button("dedication.saveDraft", action: saveDraft)
                    .disabled(viewModel.isWorking || viewModel.isStale)
            }
        }
        .task {
            await viewModel.load()
        }
    }

    private func cancel() {
        if viewModel.hasUnsavedChanges {
            isConfirmingDiscard = true
        } else {
            dismiss()
        }
    }

    private func saveDraft() {
        Task {
            if await viewModel.saveDraft() {
                dismiss()
            }
        }
    }

    private func load() {
        Task {
            await viewModel.load()
        }
    }

    private func reload() {
        Task {
            await viewModel.reload()
        }
    }
}

#if DEBUG
    #Preview("New Dedication") {
        if let application = PreviewFixtures.applications.first {
            NavigationStack {
                DedicationEditorView(
                    viewModel: PreviewFixtures.dedicationsViewModel().editorViewModel(
                        for: application, record: nil))
            }
        }
    }

    #Preview("Edit Dedication — Hebrew, Dark") {
        if let application = PreviewFixtures.applications.first {
            NavigationStack {
                DedicationEditorView(
                    viewModel: PreviewFixtures.dedicationsViewModel().editorViewModel(
                        for: application, record: PreviewFixtures.records.first))
            }
            .environment(\.locale, Locale(identifier: "he"))
            .environment(\.layoutDirection, .rightToLeft)
            .preferredColorScheme(.dark)
        }
    }
#endif
