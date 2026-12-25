import DedicationsAdminPresentation
import SwiftUI

struct ApplicationEditorView: View {
    @State private var viewModel: ApplicationEditorViewModel
    let onSaved: () -> Void

    @Environment(\.dismiss) private var dismiss

    init(viewModel: ApplicationEditorViewModel, onSaved: @escaping () -> Void) {
        _viewModel = State(initialValue: viewModel)
        self.onSaved = onSaved
    }

    var body: some View {
        @Bindable var viewModel = viewModel

        Form {
            Section("application.editor.identity") {
                TextField("application.id", text: $viewModel.applicationID)
                    .textInputAutocapitalization(.never)
                    .autocorrectionDisabled()
                    .disabled(viewModel.isEditing || viewModel.isSaving)
                    .accessibilityIdentifier("application-id")

                if viewModel.isEditing {
                    Text("application.id.immutable")
                        .font(.footnote)
                        .foregroundStyle(.secondary)
                }

                TextField("application.name", text: $viewModel.name)
                    .disabled(viewModel.isSaving)
                    .accessibilityIdentifier("application-name")

                TextField(
                    "application.bundleIdentifier",
                    text: $viewModel.bundleIdentifier
                )
                .textInputAutocapitalization(.never)
                .autocorrectionDisabled()
                .disabled(viewModel.isSaving)
                .accessibilityIdentifier("application-bundle")
            }

            ApplicationLanguagesEditor(viewModel: viewModel)

            ApplicationPresentationEditor(viewModel: viewModel)

            Section("application.editor.availability") {
                Toggle("application.active", isOn: $viewModel.isActive)
                    .disabled(viewModel.isSaving)
            }

            if let errorMessage = viewModel.errorMessage {
                Section {
                    Label(errorMessage, systemImage: "exclamationmark.triangle.fill")
                        .foregroundStyle(.red)
                        .accessibilityLabel(errorMessage)
                }
            }
        }
        .navigationTitle(
            viewModel.isEditing
                ? Text("application.editor.edit.title")
                : Text("application.editor.new.title")
        )
        .navigationBarTitleDisplayMode(.inline)
        .task {
            await viewModel.loadLanguagesInUse()
        }
        .interactiveDismissDisabled(viewModel.isSaving)
        .toolbar {
            ToolbarItem(placement: .cancellationAction) {
                Button("common.cancel", action: dismiss.callAsFunction)
                    .disabled(viewModel.isSaving)
            }
            ToolbarItem(placement: .confirmationAction) {
                Button(action: save) {
                    if viewModel.isSaving {
                        ProgressView()
                    } else {
                        Text("common.save")
                    }
                }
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

#if DEBUG
    #Preview("New Application — Hebrew RTL") {
        NavigationStack {
            ApplicationEditorView(
                viewModel: ApplicationEditorViewModel(
                    application: nil,
                    repository: PreviewApplicationsRepository()
                ),
                onSaved: {}
            )
        }
        .environment(\.locale, Locale(identifier: "he"))
        .environment(\.layoutDirection, .rightToLeft)
    }

    #Preview("Edit Application — Dark, Large Text") {
        NavigationStack {
            ApplicationEditorView(
                viewModel: ApplicationEditorViewModel(
                    application: PreviewFixtures.applications.first,
                    repository: PreviewApplicationsRepository()
                ),
                onSaved: {}
            )
        }
        .environment(\.dynamicTypeSize, .accessibility2)
        .preferredColorScheme(.dark)
    }
#endif
