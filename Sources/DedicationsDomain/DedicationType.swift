/// An administrator-defined dedication category.
public struct DedicationType: Codable, Identifiable, Equatable, Sendable {
    /// Maximum localized title length accepted by Firestore.
    public static let maximumLocalizedTitleLength = 100

    /// The type's stable dynamic identifier.
    public let id: DedicationTypeID
    /// Display titles keyed by normalized BCP 47 language identifier.
    public let localizedTitles: [LanguageIdentifier: String]
    /// Nonnegative administrator-defined display order.
    public let sortOrder: Int
    /// Whether administrators may use this type.
    public let isActive: Bool

    /// Creates a validated dynamic dedication type.
    public init(
        id: DedicationTypeID,
        localizedTitles: [LanguageIdentifier: String],
        sortOrder: Int,
        isActive: Bool
    ) throws {
        guard !localizedTitles.isEmpty else {
            throw DomainValidationError.localizedTitlesEmpty
        }
        try DomainValidation.validateLanguageCount(
            localizedTitles.count,
            field: "dedicationType.localizedTitles"
        )
        for title in localizedTitles.values {
            try DomainValidation.requireBoundedNonBlank(
                title,
                maximumLength: Self.maximumLocalizedTitleLength,
                field: "dedicationType.localizedTitle"
            )
        }
        try DomainValidation.validateSortOrder(sortOrder)

        self.id = id
        self.localizedTitles = localizedTitles
        self.sortOrder = sortOrder
        self.isActive = isActive
    }

    /// Decodes and validates a dynamic dedication type.
    public init(from decoder: any Decoder) throws {
        let container = try decoder.container(keyedBy: CodingKeys.self)
        let encodedTitles = try container.decode([String: String].self, forKey: .localizedTitles)
        var decodedTitles: [LanguageIdentifier: String] = [:]
        for (languageTag, title) in encodedTitles {
            let language = try LanguageIdentifier(languageTag)
            guard decodedTitles.updateValue(title, forKey: language) == nil else {
                throw DomainValidationError.duplicateLanguage(language)
            }
        }

        try self.init(
            id: container.decode(DedicationTypeID.self, forKey: .id),
            localizedTitles: decodedTitles,
            sortOrder: container.decode(Int.self, forKey: .sortOrder),
            isActive: container.decode(Bool.self, forKey: .isActive)
        )
    }

    /// The same type at another position.
    public func moved(to sortOrder: Int) throws -> DedicationType {
        try DedicationType(
            id: id,
            localizedTitles: localizedTitles,
            sortOrder: sortOrder,
            isActive: isActive
        )
    }

    /// Encodes language-keyed titles as a JSON-friendly keyed object.
    public func encode(to encoder: any Encoder) throws {
        var container = encoder.container(keyedBy: CodingKeys.self)
        let encodedTitles = localizedTitles.reduce(into: [String: String]()) { result, item in
            result[item.key.value] = item.value
        }

        try container.encode(id, forKey: .id)
        try container.encode(encodedTitles, forKey: .localizedTitles)
        try container.encode(sortOrder, forKey: .sortOrder)
        try container.encode(isActive, forKey: .isActive)
    }

    /// Checks that a localized title exists for every required language.
    public func validateLocalizedTitles(requiredLanguages: [LanguageIdentifier]) throws {
        let missingLanguages = Set(requiredLanguages)
            .subtracting(localizedTitles.keys)
            .sorted()
        guard missingLanguages.isEmpty else {
            throw DomainValidationError.missingTranslations(missingLanguages)
        }
    }

    private enum CodingKeys: String, CodingKey {
        case id
        case localizedTitles
        case sortOrder
        case isActive
    }
}
