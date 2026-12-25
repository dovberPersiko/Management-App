import DedicationsAdminPresentation
import DedicationsDomain
import SwiftUI

/// The type, and the text of each of the application's languages.
struct DedicationTextSection: View {
    let viewModel: DedicationEditorViewModel

    @State private var language: LanguageIdentifier?

    @Environment(\.locale) private var locale

    var body: some View {
        @Bindable var viewModel = viewModel

        Section {
            Picker("dedication.type", selection: selectedType) {
                Text("dedication.type.choose").tag(DedicationTypeID?.none)
                ForEach(viewModel.selectableTypes) { type in
                    Text(type.title(for: locale)).tag(Optional(type.id))
                }
            }

            if viewModel.form.translations.count > 1 {
                Picker("dedication.language", selection: selectedLanguage) {
                    ForEach(viewModel.form.translations) { translation in
                        Text(translation.language.value).tag(translation.language)
                    }
                }
                .pickerStyle(.segmented)
            }

            if let index = viewModel.form.translations.firstIndex(where: {
                $0.language == selectedLanguage.wrappedValue
            }) {
                TextField("dedication.name", text: $viewModel.form.translations[index].name)
                    .accessibilityIdentifier("dedication-name")
                TextField("dedication.title", text: $viewModel.form.translations[index].title)
                    .accessibilityIdentifier("dedication-title")
                TextField(
                    "dedication.details",
                    text: $viewModel.form.translations[index].details,
                    axis: .vertical
                )
                .lineLimit(3...8)
            }
        } footer: {
            VStack(alignment: .leading) {
                Text("dedication.title.footer")
                if viewModel.lacksDefaultLanguage {
                    Text("dedication.warning.default \(name(of: defaultLanguage))")
                }
                if !otherMissing.isEmpty {
                    Text(
                        "dedication.warning.missing \(otherMissing.map(name(of:)).formatted(.list(type: .and).locale(locale)))"
                    )
                }
            }
        }
    }

    private var defaultLanguage: LanguageIdentifier {
        viewModel.application.defaultLanguage
    }

    private var otherMissing: [LanguageIdentifier] {
        viewModel.missingLanguages.filter { $0 != defaultLanguage }
    }

    private var selectedType: Binding<DedicationTypeID?> {
        Binding {
            viewModel.form.typeID
        } set: {
            viewModel.chooseType($0)
        }
    }

    private var selectedLanguage: Binding<LanguageIdentifier> {
        Binding {
            language ?? viewModel.application.defaultLanguage
        } set: {
            language = $0
        }
    }

    private func name(of language: LanguageIdentifier) -> String {
        locale.localizedString(forIdentifier: language.value) ?? language.value
    }
}
