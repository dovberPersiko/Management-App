import DedicationsDomain

extension DedicationRecord {
    /// The draft text shown in lists: the preferred language, else the first by language tag.
    public func displayTranslation(
        preferring language: LanguageIdentifier?
    ) -> DedicationTranslation? {
        if let language, let translation = draft.translations[language] {
            return translation
        }
        return draft.translations.min { $0.key < $1.key }?.value
    }
}
