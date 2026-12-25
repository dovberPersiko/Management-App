/// Why a dedication type cannot be saved or deleted.
public enum DedicationTypeActionError: Error, Equatable, Sendable {
    /// No title was entered in any language.
    case titleRequired
    /// The entered language tag is not valid.
    case invalidLanguage
    /// The language already has a title field.
    case duplicateLanguage
    /// A type has titles in at most five languages.
    case tooManyLanguages
    /// Dedications use it, so it can be archived but not deleted.
    case inUse
}
