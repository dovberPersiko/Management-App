/// What a client app may know about the application it is.
public struct PublishedApplication: Codable, Equatable, Sendable {
    /// Languages the application shows.
    public let supportedLanguages: [LanguageIdentifier]
    /// The language used when the reader's has no text.
    public let defaultLanguage: LanguageIdentifier
    /// How dedications are shown.
    public let presentation: PresentationSettings
    /// Changes with every change to the application's public data. Only compare it.
    public let revision: String

    /// Creates the public description of an application.
    public init(
        supportedLanguages: [LanguageIdentifier],
        defaultLanguage: LanguageIdentifier,
        presentation: PresentationSettings,
        revision: String
    ) {
        self.supportedLanguages = supportedLanguages
        self.defaultLanguage = defaultLanguage
        self.presentation = presentation
        self.revision = revision
    }
}
