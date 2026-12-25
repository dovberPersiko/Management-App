/// What a reader of one language sees of a dedication. The administrator's preview and client
/// apps both decide it here.
public struct DedicationText: Equatable, Sendable {
    /// The type's label, or `nil` when it is hidden, missing, or only repeats the heading.
    public let typeTitle: String?
    /// The heading.
    public let title: String
    /// The person or subject.
    public let name: String
    /// The supporting text, unless there is none or the application hides it.
    public let details: String?
    /// The language the text is in.
    public let language: LanguageIdentifier

    /// The text to show, or `nil` when the dedication is hidden for want of it.
    ///
    /// - Parameters:
    ///   - entries: The complete texts, by language.
    ///   - typeTitles: The type's names, by language.
    public init?(
        entries: [LanguageIdentifier: (title: String, name: String, details: String?)],
        typeTitles: [LanguageIdentifier: String],
        requested: LanguageIdentifier,
        default defaultLanguage: LanguageIdentifier,
        presentation: PresentationSettings
    ) {
        guard
            let language = LanguageFallback.language(
                requested: requested, default: defaultLanguage, available: entries.keys),
            let entry = entries[language]
        else {
            return nil
        }
        // The label is in the language of the text or a broader form of it, or else left out, so
        // that one card does not mix languages.
        let label = LanguageFallback.language(
            requested: language, default: language, available: typeTitles.keys
        )
        .flatMap { typeTitles[$0] }

        self.language = language
        title = entry.title
        name = entry.name
        details = presentation.showsDescription ? entry.details : nil
        typeTitle = presentation.showsTypeTitle && label != entry.title ? label : nil
    }
}
