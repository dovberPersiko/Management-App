import DedicationsAdminPresentation
import SwiftUI

struct DedicationTypeEditorView: View {
    @State private var viewModel: DedicationTypeEditorViewModel
    let onSaved: () -> Void

    @Environment(\.dismiss) private var dismiss

    init(viewModel: DedicationTypeEditorViewModel, onSaved: @escaping () -> Void) {
        _viewModel = State(initialValue: viewModel)
        self.onSaved = onSaved
    }

    var body: some View {
        @Bindable var viewModel = viewModel

        Form {
            Section("types.editor.titles") {
                ForEach($viewModel.titles) { $title in
                    LabeledContent(title.language) {
                        TextField("types.editor.title", text: $title.text)
                            .accessibilityIdentifier("type-title-\(title.language)")
                    }
                }

                HStack {
                    TextField("application.language.tag", text: $viewModel.languageInput)
                        .textInputAutocapitalization(.never)
                        .autocorrectionDisabled()
                        .submitLabel(.done)
                        .onSubmit(viewModel.addLanguage)

                    Button(
                        "application.language.add",
                        systemImage: "plus",
                        action: viewModel.addLanguage
                    )
                    .labelStyle(.iconOnly)
                    .frame(
                        minWidth: AdminDesign.minimumTapTarget,
                        minHeight: AdminDesign.minimumTapTarget
                    )
                }
            }

            Section {
                Toggle("types.editor.active", isOn: $viewModel.isActive)
            }

            if let errorMessage = viewModel.errorMessage {
                Section {
                    Label(errorMessage, systemImage: "exclamationmark.triangle.fill")
                        .foregroundStyle(.red)
                        .accessibilityLabel(errorMessage)
                }
            }
        }
        .disabled(viewModel.isSaving)
        .navigationTitle(
            viewModel.isEditing ? Text("types.editor.edit.title") : Text("types.editor.new.title")
        )
        .navigationBarTitleDisplayMode(.inline)
        .interactiveDismissDisabled(viewModel.isSaving)
        .toolbar {
            ToolbarItem(placement: .cancellationAction) {
                Button("common.cancel", action: dismiss.callAsFunction)
                    .disabled(viewModel.isSaving)
            }
            ToolbarItem(placement: .confirmationAction) {
                Button("common.save", action: save)
                    .disabled(viewModel.isSaving)
            }
        }
    }

    private func save() {
        Task {
            if await viewModel.save() {
                onSaved()
                dismiss()
            }
        }
    }
}
