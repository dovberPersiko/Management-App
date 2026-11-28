/// A user-correctable validation failure in the application editor.
public enum ApplicationEditorInputError: Error, Equatable, Sendable {
    case applicationIDRequired
    case nameRequired
    case bundleIdentifierRequired
    case languageRequired
    case invalidLanguage
    case duplicateLanguage
    case tooManyLanguages
    case defaultLanguageRequired
}
