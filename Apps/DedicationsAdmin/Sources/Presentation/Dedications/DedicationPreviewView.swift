import DedicationsAdminPresentation
import DedicationsDomain
import SwiftUI

/// Shows the fields, saved or not, as a client app would.
struct DedicationPreviewView: View {
    let viewModel: DedicationEditorViewModel

    @State private var language: LanguageIdentifier
    @State private var placement = DedicationPlacement.dedicationsScreen
    @State private var isFeatured: Bool
    /// The card's direction, or `nil` to follow the language of its text.
    @State private var forcedDirection: LayoutDirection?
    /// The card's appearance, or `nil` until changed, to follow the device.
    @State private var chosenDark: Bool?
    @State private var textSize = DynamicTypeSize.large

    @Environment(\.locale) private var locale
    @Environment(\.colorScheme) private var colorScheme

    init(viewModel: DedicationEditorViewModel) {
        self.viewModel = viewModel
        _language = State(initialValue: viewModel.application.defaultLanguage)
        _isFeatured = State(initialValue: viewModel.form.isFeatured)
    }

    var body: some View {
        Form {
            Section {
                if !viewModel.form.placements.contains(placement) {
                    Text("preview.notPlaced")
                } else if let preview = viewModel.preview(language: language) {
                    DedicationPreviewCard(preview: preview, isFeatured: isFeatured)
                        .environment(
                            \.layoutDirection, forcedDirection ?? direction(of: preview.language)
                        )
                        .environment(\.colorScheme, isDark.wrappedValue ? .dark : .light)
                        .dynamicTypeSize(textSize)
                        .listRowInsets(EdgeInsets())
                } else {
                    Text("preview.hidden")
                }
            } footer: {
                if let preview = viewModel.preview(language: language),
                    preview.language != language
                {
                    Text("preview.fallback \(name(of: preview.language))")
                }
            }

            Section {
                Picker("dedication.language", selection: $language) {
                    ForEach(viewModel.application.supportedLanguages, id: \.self) { language in
                        Text(name(of: language)).tag(language)
                    }
                }
                Picker("preview.placement", selection: $placement) {
                    Text("preview.placement.list").tag(DedicationPlacement.dedicationsScreen)
                    Text("preview.placement.splash").tag(DedicationPlacement.splash)
                }
                Toggle("dedications.featured", isOn: $isFeatured)
                Picker("preview.direction", selection: $forcedDirection) {
                    Text("preview.direction.automatic").tag(LayoutDirection?.none)
                    Text("preview.direction.rightToLeft").tag(Optional(LayoutDirection.rightToLeft))
                    Text("preview.direction.leftToRight").tag(Optional(LayoutDirection.leftToRight))
                }
                Toggle("preview.dark", isOn: isDark)
                Picker("preview.textSize", selection: $textSize) {
                    Text("preview.textSize.small").tag(DynamicTypeSize.small)
                    Text("preview.textSize.standard").tag(DynamicTypeSize.large)
                    Text("preview.textSize.large").tag(DynamicTypeSize.xxxLarge)
                    Text("preview.textSize.accessibility").tag(DynamicTypeSize.accessibility3)
                }
            }
        }
        .navigationTitle("preview.title")
        .navigationBarTitleDisplayMode(.inline)
    }

    private var isDark: Binding<Bool> {
        Binding(
            get: { chosenDark ?? (colorScheme == .dark) },
            set: { chosenDark = $0 }
        )
    }

    private func direction(of language: LanguageIdentifier) -> LayoutDirection {
        Locale.Language(identifier: language.value).characterDirection == .rightToLeft
            ? .rightToLeft : .leftToRight
    }

    private func name(of language: LanguageIdentifier) -> String {
        locale.localizedString(forIdentifier: language.value) ?? language.value
    }
}

#if DEBUG
    #Preview("Preview — Hebrew, Dark") {
        if let application = PreviewFixtures.applications.first {
            NavigationStack {
                DedicationPreviewView(
                    viewModel: PreviewFixtures.dedicationsViewModel().editorViewModel(
                        for: application, record: PreviewFixtures.records.first))
            }
            .environment(\.locale, Locale(identifier: "he"))
            .environment(\.layoutDirection, .rightToLeft)
            .preferredColorScheme(.dark)
        }
    }
#endif
