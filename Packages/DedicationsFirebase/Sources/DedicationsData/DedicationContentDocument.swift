import DedicationsDomain
import Foundation

/// One version of a dedication, stored in the `draft` and `published` maps of a record.
public struct DedicationContentDocument: Codable, Equatable, Sendable {
    /// Stable dynamic dedication type identifier.
    public let typeId: String
    /// Localized content keyed by normalized BCP 47 language identifier.
    public let translations: [String: DedicationTranslationDocument]
    /// Whether the dedication receives featured presentation treatment.
    public let isFeatured: Bool
    /// Display placements.
    public let placements: [DedicationPlacement]
    /// Optional first eligible display instant.
    public let startDate: Date?
    /// Optional instant from which the dedication is no longer shown.
    public let endDate: Date?

    /// Creates a document from validated content.
    public init(content: DedicationContent) {
        self.typeId = content.typeId.value
        self.translations = FirestoreDocumentMapping.translations(from: content.translations)
        self.isFeatured = content.isFeatured
        self.placements = content.placements.sorted { $0.rawValue < $1.rawValue }
        self.startDate = content.schedule.startDate
        self.endDate = content.schedule.endDate
    }

    /// Converts the document into validated content.
    public func domainValue() throws -> DedicationContent {
        try DedicationContent(
            typeId: DedicationTypeID(typeId),
            translations: FirestoreDocumentMapping.domainTranslations(from: translations),
            isFeatured: isFeatured,
            placements: Set(placements),
            schedule: PublicationSchedule(startDate: startDate, endDate: endDate)
        )
    }
}
