import Foundation

/// An iOS application whose dedications are managed by the system.
public struct Application: Codable, Identifiable, Equatable, Sendable {
    /// Maximum languages supported by the Firestore document contract.
    public static let maximumSupportedLanguageCount = DomainValidation.maximumLanguageCount
    /// Maximum administrator-facing name length accepted by Firestore.
    public static let maximumNameLength = 200
    /// Maximum bundle identifier length accepted by Firestore.
    public static let maximumBundleIdentifierLength = 255

    /// The application's stable domain identifier.
    public let id: ApplicationID
    /// The administrator-facing application name.
    public let name: String
    /// The application's reverse-DNS bundle identifier.
    public let bundleIdentifier: String
    /// Ordered BCP 47 language identifiers supported by the application.
    public let supportedLanguages: [LanguageIdentifier]
    /// The language used when localized content is unavailable.
    public let defaultLanguage: LanguageIdentifier
    /// Whether the application can receive active dedications.
    public let isActive: Bool
    /// The instant when the application record was created.
    public let createdAt: Date
    /// The instant when the application record was last updated.
    public let updatedAt: Date

    /// Creates a validated application.
    public init(
        id: ApplicationID,
        name: String,
        bundleIdentifier: String,
        supportedLanguages: [LanguageIdentifier],
        defaultLanguage: LanguageIdentifier,
        isActive: Bool,
        createdAt: Date,
        updatedAt: Date
    ) throws {
        try DomainValidation.requireBoundedNonBlank(
            name,
            maximumLength: Self.maximumNameLength,
            field: "application.name"
        )
        try DomainValidation.validateBundleIdentifier(
            bundleIdentifier,
            maximumLength: Self.maximumBundleIdentifierLength
        )
        guard !supportedLanguages.isEmpty else {
            throw DomainValidationError.supportedLanguagesEmpty
        }
        try DomainValidation.validateLanguageCount(
            supportedLanguages.count,
            field: "application.supportedLanguages"
        )

        var uniqueLanguages: Set<LanguageIdentifier> = []
        for language in supportedLanguages {
            guard uniqueLanguages.insert(language).inserted else {
                throw DomainValidationError.duplicateLanguage(language)
            }
        }

        guard uniqueLanguages.contains(defaultLanguage) else {
            throw DomainValidationError.defaultLanguageNotSupported(defaultLanguage)
        }
        try DomainValidation.validateAuditDates(createdAt: createdAt, updatedAt: updatedAt)

        self.id = id
        self.name = name
        self.bundleIdentifier = bundleIdentifier
        self.supportedLanguages = supportedLanguages
        self.defaultLanguage = defaultLanguage
        self.isActive = isActive
        self.createdAt = createdAt
        self.updatedAt = updatedAt
    }

    /// Decodes and validates an application.
    public init(from decoder: any Decoder) throws {
        let container = try decoder.container(keyedBy: CodingKeys.self)
        try self.init(
            id: container.decode(ApplicationID.self, forKey: .id),
            name: container.decode(String.self, forKey: .name),
            bundleIdentifier: container.decode(String.self, forKey: .bundleIdentifier),
            supportedLanguages: container.decode(
                [LanguageIdentifier].self,
                forKey: .supportedLanguages
            ),
            defaultLanguage: container.decode(LanguageIdentifier.self, forKey: .defaultLanguage),
            isActive: container.decode(Bool.self, forKey: .isActive),
            createdAt: container.decode(Date.self, forKey: .createdAt),
            updatedAt: container.decode(Date.self, forKey: .updatedAt)
        )
    }

    /// Validates that a dedication belongs to this application and has text in its default
    /// language. Other supported languages are optional (decision D4).
    public func validate(dedication: Dedication) throws {
        try validateOwnership(dedication.applicationId)
        try dedication.validateTranslations(requiredLanguages: [defaultLanguage])
    }

    /// Validates that a version of a dedication can be published in this application.
    public func validate(content: DedicationContent, of applicationId: ApplicationID) throws {
        try validateOwnership(applicationId)
        guard content.translations[defaultLanguage] != nil else {
            throw DomainValidationError.missingTranslations([defaultLanguage])
        }
    }

    /// Supported languages that have no text, in the application's order. Administrators are
    /// warned about them, and readers of those languages see the default language.
    public func missingLanguages<Text>(
        in translations: [LanguageIdentifier: Text]
    ) -> [LanguageIdentifier] {
        supportedLanguages.filter { translations[$0] == nil }
    }

    private func validateOwnership(_ applicationId: ApplicationID) throws {
        guard applicationId == id else {
            throw DomainValidationError.applicationMismatch(expected: id, actual: applicationId)
        }
    }
}
