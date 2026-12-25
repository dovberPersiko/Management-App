/// Why an application cannot be changed in the way that was asked.
public enum ApplicationActionError: Error, Equatable, Sendable {
    /// It owns dedications, including removed ones, so it cannot be deleted.
    case hasDedications
    /// Stored texts fall back to the default language, so it cannot change while there are any.
    case defaultLanguageLocked
    /// A dedication still has text in this language, so it cannot be removed.
    case languageInUse(String)
}
