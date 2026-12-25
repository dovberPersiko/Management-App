import DedicationsDomain
import Foundation

/// Public fields stored at `publishedApps/{appId}/dedications/{dedicationId}`.
public struct PublishedDedicationDocument: Codable, Equatable, Sendable {
    /// Published document contract version.
    public let schemaVersion: Int
    /// Stable dynamic dedication type identifier.
    public let typeId: String
    /// Localized content keyed by normalized BCP 47 language identifier.
    public let translations: [String: DedicationTranslationDocument]
    /// Whether the dedication receives featured presentation treatment.
    public let isFeatured: Bool
    /// Public display placements.
    public let placements: [DedicationPlacement]
    /// Optional first eligible display instant.
    public let startDate: Date?
    /// Optional instant from which the dedication is no longer shown.
    public let endDate: Date?
    /// Nonnegative primary display order.
    public let sortOrder: Int
    /// Resolved server timestamp of the latest publication.
    public let publishedAt: Date

    /// Creates the public copy of published content.
    public init(content: DedicationContent, sortOrder: Int, publishedAt: Date) {
        let stored = DedicationContentDocument(content: content)
        self.schemaVersion = FirestoreSchema.publishedVersion
        self.typeId = stored.typeId
        self.translations = stored.translations
        self.isFeatured = stored.isFeatured
        self.placements = stored.placements
        self.startDate = stored.startDate
        self.endDate = stored.endDate
        self.sortOrder = sortOrder
        self.publishedAt = publishedAt
    }

    /// Verifies that this public projection is supported by the current SDK.
    public func validateSchemaVersion() throws {
        guard schemaVersion == FirestoreSchema.publishedVersion else {
            throw FirestoreSchemaError.unsupportedPublishedSchemaVersion(schemaVersion)
        }
    }

    /// Converts this public document into a domain projection, with the type's titles from
    /// the public catalog.
    public func domainValue(
        id: DedicationID,
        applicationId: ApplicationID,
        typeTitles: [String: String]
    ) throws -> PublishedDedication {
        try validateSchemaVersion()
        return try PublishedDedication(
            id: id,
            applicationId: applicationId,
            typeId: try DedicationTypeID(typeId),
            typeTitles: FirestoreDocumentMapping.domainLocalizedStrings(from: typeTitles),
            translations: FirestoreDocumentMapping.domainTranslations(from: translations),
            isFeatured: isFeatured,
            placements: Set(placements),
            startDate: startDate,
            endDate: endDate,
            sortOrder: sortOrder,
            publishedAt: publishedAt
        )
    }
}
