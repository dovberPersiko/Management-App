import DedicationsDomain

/// Why the editor's fields cannot be saved or published.
public enum DedicationEditorError: Error, Equatable, Sendable {
    /// No dedication type is chosen.
    case typeRequired
    /// No language has any text.
    case textRequired
    /// A language has some text, but no name or no title.
    case incompleteTranslation(LanguageIdentifier)
    /// The dedication is not shown anywhere.
    case placementRequired
    /// The end is not after the start.
    case invalidDates
    /// Publishing needs text in the application's default language.
    case defaultLanguageRequired(LanguageIdentifier)
}
