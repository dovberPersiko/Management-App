import Foundation

/// Consumer-visible dedication projected from published content.
public struct PublishedDedication: Codable, Identifiable, Equatable, Sendable {
    /// Stable identifier within the owning application's published collection.
    public let id: DedicationID
    /// Application that owns this published dedication.
    public let applicationId: ApplicationID
    /// Dynamic dedication type identifier.
    public let typeId: DedicationTypeID
    /// The type's public titles, empty when the type is not in the public catalog.
    public let typeTitles: [LanguageIdentifier: String]
    /// Localized dedication content.
    public let translations: [LanguageIdentifier: DedicationTranslation]
    /// Whether the dedication receives featured presentation treatment.
    public let isFeatured: Bool
    /// Locations where the dedication may be displayed.
    public let placements: Set<DedicationPlacement>
    /// Optional first eligible display instant.
    public let startDate: Date?
    /// Optional last eligible display instant.
    public let endDate: Date?
    /// Nonnegative display order.
    public let sortOrder: Int
    /// Instant when this public projection was last published.
    public let publishedAt: Date

    /// Creates a validated published dedication.
    public init(
        id: DedicationID,
        applicationId: ApplicationID,
        typeId: DedicationTypeID,
        typeTitles: [LanguageIdentifier: String],
        translations: [LanguageIdentifier: DedicationTranslation],
        isFeatured: Bool,
        placements: Set<DedicationPlacement>,
        startDate: Date?,
        endDate: Date?,
        sortOrder: Int,
        publishedAt: Date
    ) throws {
        try DomainValidation.validateLanguageCount(
            typeTitles.count,
            field: "publishedDedication.typeTitles"
        )
        for title in typeTitles.values {
            try DomainValidation.requireBoundedNonBlank(
                title,
                maximumLength: DedicationType.maximumLocalizedTitleLength,
                field: "publishedDedication.typeTitle"
            )
        }
        guard !translations.isEmpty else {
            throw DomainValidationError.translationsEmpty
        }
        try DomainValidation.validateLanguageCount(
            translations.count,
            field: "publishedDedication.translations"
        )
        guard !placements.isEmpty else {
            throw DomainValidationError.placementsEmpty
        }
        _ = try PublicationSchedule(startDate: startDate, endDate: endDate)
        try DomainValidation.validateSortOrder(sortOrder)

        self.id = id
        self.applicationId = applicationId
        self.typeId = typeId
        self.typeTitles = typeTitles
        self.translations = translations
        self.isFeatured = isFeatured
        self.placements = placements
        self.startDate = startDate
        self.endDate = endDate
        self.sortOrder = sortOrder
        self.publishedAt = publishedAt
    }

    /// The same dedication with the type titles of the current catalog.
    public func withTypeTitles(
        _ typeTitles: [LanguageIdentifier: String]
    ) throws -> PublishedDedication {
        try PublishedDedication(
            id: id,
            applicationId: applicationId,
            typeId: typeId,
            typeTitles: typeTitles,
            translations: translations,
            isFeatured: isFeatured,
            placements: placements,
            startDate: startDate,
            endDate: endDate,
            sortOrder: sortOrder,
            publishedAt: publishedAt
        )
    }

    /// Decodes and validates a published dedication.
    public init(from decoder: any Decoder) throws {
        let container = try decoder.container(keyedBy: CodingKeys.self)
        let encodedTitles = try container.decode([String: String].self, forKey: .typeTitles)
        let encodedTranslations = try container.decode(
            [String: DedicationTranslation].self,
            forKey: .translations
        )

        try self.init(
            id: container.decode(DedicationID.self, forKey: .id),
            applicationId: container.decode(ApplicationID.self, forKey: .applicationId),
            typeId: container.decode(DedicationTypeID.self, forKey: .typeId),
            typeTitles: try Self.localizedTitles(from: encodedTitles),
            translations: try Self.translations(from: encodedTranslations),
            isFeatured: container.decode(Bool.self, forKey: .isFeatured),
            placements: container.decode(Set<DedicationPlacement>.self, forKey: .placements),
            startDate: container.decodeIfPresent(Date.self, forKey: .startDate),
            endDate: container.decodeIfPresent(Date.self, forKey: .endDate),
            sortOrder: container.decode(Int.self, forKey: .sortOrder),
            publishedAt: container.decode(Date.self, forKey: .publishedAt)
        )
    }

    /// Encodes language-keyed fields as JSON-friendly keyed objects.
    public func encode(to encoder: any Encoder) throws {
        var container = encoder.container(keyedBy: CodingKeys.self)

        try container.encode(id, forKey: .id)
        try container.encode(applicationId, forKey: .applicationId)
        try container.encode(typeId, forKey: .typeId)
        try container.encode(
            typeTitles.reduce(into: [String: String]()) { result, item in
                result[item.key.value] = item.value
            },
            forKey: .typeTitles
        )
        try container.encode(
            translations.reduce(into: [String: DedicationTranslation]()) { result, item in
                result[item.key.value] = item.value
            },
            forKey: .translations
        )
        try container.encode(isFeatured, forKey: .isFeatured)
        try container.encode(
            placements.sorted { $0.rawValue < $1.rawValue },
            forKey: .placements
        )
        try container.encodeIfPresent(startDate, forKey: .startDate)
        try container.encodeIfPresent(endDate, forKey: .endDate)
        try container.encode(sortOrder, forKey: .sortOrder)
        try container.encode(publishedAt, forKey: .publishedAt)
    }

    private static func localizedTitles(
        from encoded: [String: String]
    ) throws -> [LanguageIdentifier: String] {
        var values: [LanguageIdentifier: String] = [:]
        for (tag, title) in encoded {
            let language = try LanguageIdentifier(tag)
            guard values.updateValue(title, forKey: language) == nil else {
                throw DomainValidationError.duplicateLanguage(language)
            }
        }
        return values
    }

    private static func translations(
        from encoded: [String: DedicationTranslation]
    ) throws -> [LanguageIdentifier: DedicationTranslation] {
        var values: [LanguageIdentifier: DedicationTranslation] = [:]
        for (tag, translation) in encoded {
            let language = try LanguageIdentifier(tag)
            guard values.updateValue(translation, forKey: language) == nil else {
                throw DomainValidationError.duplicateLanguage(language)
            }
        }
        return values
    }

    private enum CodingKeys: String, CodingKey {
        case id
        case applicationId
        case typeId
        case typeTitles
        case translations
        case isFeatured
        case placements
        case startDate
        case endDate
        case sortOrder
        case publishedAt
    }
}
