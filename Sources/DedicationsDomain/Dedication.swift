import Foundation

/// A text-only dedication configured for one application.
public struct Dedication: Codable, Identifiable, Equatable, Sendable {
    /// The dedication's stable identifier.
    public let id: DedicationID
    /// The application that owns this dedication.
    public let applicationId: ApplicationID
    /// The dynamic dedication type identifier.
    public let typeId: DedicationTypeID
    /// Localized content keyed by normalized BCP 47 language identifier.
    public let translations: [LanguageIdentifier: DedicationTranslation]
    /// Whether the dedication receives featured presentation treatment.
    public let isFeatured: Bool
    /// All locations where the dedication can be displayed.
    public let placements: Set<DedicationPlacement>
    /// Whether the dedication is remotely enabled.
    public let isActive: Bool
    /// Optional first instant when the dedication is eligible for display.
    public let startDate: Date?
    /// Optional last instant when the dedication is eligible for display.
    public let endDate: Date?
    /// Nonnegative administrator-defined display order.
    public let sortOrder: Int
    /// The instant when the dedication record was created.
    public let createdAt: Date
    /// The instant when the dedication record was last updated.
    public let updatedAt: Date

    /// Creates a validated dedication.
    public init(
        id: DedicationID,
        applicationId: ApplicationID,
        typeId: DedicationTypeID,
        translations: [LanguageIdentifier: DedicationTranslation],
        isFeatured: Bool,
        placements: Set<DedicationPlacement>,
        isActive: Bool,
        startDate: Date?,
        endDate: Date?,
        sortOrder: Int,
        createdAt: Date,
        updatedAt: Date
    ) throws {
        guard !translations.isEmpty else {
            throw DomainValidationError.translationsEmpty
        }
        try DomainValidation.validateLanguageCount(
            translations.count,
            field: "dedication.translations"
        )
        guard !placements.isEmpty else {
            throw DomainValidationError.placementsEmpty
        }
        if let startDate, let endDate, startDate >= endDate {
            throw DomainValidationError.invalidSchedule(
                startDate: startDate,
                endDate: endDate
            )
        }
        try DomainValidation.validateSortOrder(sortOrder)
        try DomainValidation.validateAuditDates(createdAt: createdAt, updatedAt: updatedAt)

        self.id = id
        self.applicationId = applicationId
        self.typeId = typeId
        self.translations = translations
        self.isFeatured = isFeatured
        self.placements = placements
        self.isActive = isActive
        self.startDate = startDate
        self.endDate = endDate
        self.sortOrder = sortOrder
        self.createdAt = createdAt
        self.updatedAt = updatedAt
    }

    /// Decodes and validates a dedication.
    public init(from decoder: any Decoder) throws {
        let container = try decoder.container(keyedBy: CodingKeys.self)
        let encodedTranslations = try container.decode(
            [String: DedicationTranslation].self,
            forKey: .translations
        )
        var decodedTranslations: [LanguageIdentifier: DedicationTranslation] = [:]
        for (languageTag, translation) in encodedTranslations {
            let language = try LanguageIdentifier(languageTag)
            guard decodedTranslations.updateValue(translation, forKey: language) == nil else {
                throw DomainValidationError.duplicateLanguage(language)
            }
        }

        try self.init(
            id: container.decode(DedicationID.self, forKey: .id),
            applicationId: container.decode(ApplicationID.self, forKey: .applicationId),
            typeId: container.decode(DedicationTypeID.self, forKey: .typeId),
            translations: decodedTranslations,
            isFeatured: container.decode(Bool.self, forKey: .isFeatured),
            placements: container.decode(Set<DedicationPlacement>.self, forKey: .placements),
            isActive: container.decode(Bool.self, forKey: .isActive),
            startDate: container.decodeIfPresent(Date.self, forKey: .startDate),
            endDate: container.decodeIfPresent(Date.self, forKey: .endDate),
            sortOrder: container.decode(Int.self, forKey: .sortOrder),
            createdAt: container.decode(Date.self, forKey: .createdAt),
            updatedAt: container.decode(Date.self, forKey: .updatedAt)
        )
    }

    /// Encodes language-keyed content as a JSON-friendly keyed object.
    public func encode(to encoder: any Encoder) throws {
        var container = encoder.container(keyedBy: CodingKeys.self)
        let encodedTranslations = translations.reduce(
            into: [String: DedicationTranslation]()
        ) { result, item in
            result[item.key.value] = item.value
        }

        try container.encode(id, forKey: .id)
        try container.encode(applicationId, forKey: .applicationId)
        try container.encode(typeId, forKey: .typeId)
        try container.encode(encodedTranslations, forKey: .translations)
        try container.encode(isFeatured, forKey: .isFeatured)
        try container.encode(
            placements.sorted { $0.rawValue < $1.rawValue },
            forKey: .placements
        )
        try container.encode(isActive, forKey: .isActive)
        try container.encodeIfPresent(startDate, forKey: .startDate)
        try container.encodeIfPresent(endDate, forKey: .endDate)
        try container.encode(sortOrder, forKey: .sortOrder)
        try container.encode(createdAt, forKey: .createdAt)
        try container.encode(updatedAt, forKey: .updatedAt)
    }

    /// Checks that content exists for every required language.
    public func validateTranslations(requiredLanguages: [LanguageIdentifier]) throws {
        let missingLanguages = Set(requiredLanguages)
            .subtracting(translations.keys)
            .sorted()
        guard missingLanguages.isEmpty else {
            throw DomainValidationError.missingTranslations(missingLanguages)
        }
    }

    private enum CodingKeys: String, CodingKey {
        case id
        case applicationId
        case typeId
        case translations
        case isFeatured
        case placements
        case isActive
        case startDate
        case endDate
        case sortOrder
        case createdAt
        case updatedAt
    }
}
