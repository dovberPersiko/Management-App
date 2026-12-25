import DedicationsDomain

/// What copying a dedication into another application would keep and lack. Nothing is
/// translated or transliterated, so the administrator sees this before the copy is made.
public struct DedicationCopyPlan: Equatable, Sendable {
    /// Languages of the target application that the dedication has no text in.
    public let missingLanguages: [LanguageIdentifier]
    /// Languages with text that the target does not support, so it is left behind.
    public let droppedLanguages: [LanguageIdentifier]
    /// Whether any text remains. Without it there is nothing to copy.
    public let canCopy: Bool
    /// Whether the target's default language is missing, which blocks publishing there.
    public let lacksDefaultLanguage: Bool

    /// Compares a dedication's text with the target application's languages.
    public init(content: DedicationContent, target: Application) {
        missingLanguages = target.missingLanguages(in: content.translations)
        droppedLanguages = content.translations.keys
            .filter { !target.supportedLanguages.contains($0) }
            .sorted()
        canCopy = content.translations.keys.contains(where: target.supportedLanguages.contains)
        lacksDefaultLanguage = content.translations[target.defaultLanguage] == nil
    }
}
