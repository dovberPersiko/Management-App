/// One version of a dedication: everything that reaches the public only when it is published.
public struct DedicationContent: Codable, Equatable, Sendable {
    /// The dynamic dedication type identifier.
    public let typeId: DedicationTypeID
    /// Localized text keyed by normalized BCP 47 language identifier.
    public let translations: [LanguageIdentifier: DedicationTranslation]
    /// Whether the dedication receives featured presentation treatment.
    public let isFeatured: Bool
    /// All locations where the dedication can be displayed.
    public let placements: Set<DedicationPlacement>
    /// The period in which the dedication is displayed.
    public let schedule: PublicationSchedule

    /// Creates validated content. A draft needs text in at least one language; publishing also
    /// requires the application's default language.
    public init(
        typeId: DedicationTypeID,
        translations: [LanguageIdentifier: DedicationTranslation],
        isFeatured: Bool,
        placements: Set<DedicationPlacement>,
        schedule: PublicationSchedule
    ) throws {
        guard !translations.isEmpty else {
            throw DomainValidationError.translationsEmpty
        }
        try DomainValidation.validateLanguageCount(
            translations.count,
            field: "dedicationContent.translations"
        )
        guard !placements.isEmpty else {
            throw DomainValidationError.placementsEmpty
        }

        self.typeId = typeId
        self.translations = translations
        self.isFeatured = isFeatured
        self.placements = placements
        self.schedule = schedule
    }

    /// The same content with only the text that exists in `languages`, for copying to another
    /// application. Nothing is translated or transliterated. Throws `translationsEmpty` when no
    /// text remains.
    public func restricted(to languages: [LanguageIdentifier]) throws -> DedicationContent {
        try DedicationContent(
            typeId: typeId,
            translations: translations.filter { languages.contains($0.key) },
            isFeatured: isFeatured,
            placements: placements,
            schedule: schedule
        )
    }

    /// Decodes and validates content.
    public init(from decoder: any Decoder) throws {
        let container = try decoder.container(keyedBy: CodingKeys.self)
        try self.init(
            typeId: container.decode(DedicationTypeID.self, forKey: .typeId),
            translations: LanguageKeyed.decode(
                container.decode([String: DedicationTranslation].self, forKey: .translations)
            ),
            isFeatured: container.decode(Bool.self, forKey: .isFeatured),
            placements: container.decode(Set<DedicationPlacement>.self, forKey: .placements),
            schedule: container.decode(PublicationSchedule.self, forKey: .schedule)
        )
    }

    /// Encodes language-keyed text as a JSON object.
    public func encode(to encoder: any Encoder) throws {
        var container = encoder.container(keyedBy: CodingKeys.self)
        try container.encode(typeId, forKey: .typeId)
        try container.encode(LanguageKeyed.encode(translations), forKey: .translations)
        try container.encode(isFeatured, forKey: .isFeatured)
        try container.encode(placements.sorted { $0.rawValue < $1.rawValue }, forKey: .placements)
        try container.encode(schedule, forKey: .schedule)
    }

    private enum CodingKeys: String, CodingKey {
        case typeId
        case translations
        case isFeatured
        case placements
        case schedule
    }
}
