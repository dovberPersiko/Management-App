import DedicationsAdminPresentation
import SwiftUI

struct ApplicationLanguagesEditor: View {
    @Bindable var viewModel: ApplicationEditorViewModel

    var body: some View {
        Section {
            ForEach(viewModel.supportedLanguages, id: \.self) { language in
                HStack {
                    Text(language)
                        .frame(maxWidth: .infinity, alignment: .leading)
                    Button(
                        "application.language.remove",
                        systemImage: "minus.circle",
                        role: .destructive
                    ) {
                        viewModel.removeLanguage(language)
                    }
                    .labelStyle(.iconOnly)
                    .frame(
                        minWidth: AdminDesign.minimumTapTarget,
                        minHeight: AdminDesign.minimumTapTarget
                    )
                    .disabled(viewModel.isSaving)
                }
            }

            HStack {
                TextField("application.language.tag", text: $viewModel.languageInput)
                    .textInputAutocapitalization(.never)
                    .autocorrectionDisabled()
                    .submitLabel(.done)
                    .onSubmit(addLanguage)
                    .accessibilityIdentifier("application-language")

                Button("application.language.add", systemImage: "plus", action: addLanguage)
                    .labelStyle(.iconOnly)
                    .frame(
                        minWidth: AdminDesign.minimumTapTarget,
                        minHeight: AdminDesign.minimumTapTarget
                    )
            }
            .disabled(viewModel.isSaving)

            if !viewModel.supportedLanguages.isEmpty {
                Picker("application.defaultLanguage", selection: $viewModel.defaultLanguage) {
                    ForEach(viewModel.supportedLanguages, id: \.self) { language in
                        Text(language).tag(language)
                    }
                }
                .disabled(viewModel.isDefaultLanguageLocked || viewModel.isSaving)
            }
        } header: {
            Text("application.editor.languages")
        } footer: {
            if viewModel.isDefaultLanguageLocked {
                Text("application.error.defaultLanguageLocked")
            }
        }
    }

    private func addLanguage() {
        viewModel.addLanguage()
    }
}
