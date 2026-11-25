import DedicationsDomain
import Foundation

/// Minimal public fields stored at `publishedApps/{appId}/dedications/{dedicationId}`.
public struct PublishedDedicationDocument: Codable, Equatable, Sendable {
    /// Published document contract version.
    public let schemaVersion: Int
    /// Stable dynamic dedication type identifier.
    public let typeId: String
    /// Public localized titles copied from the referenced dynamic type.
    public let typeTitles: [String: String]
    /// Localized content keyed by normalized BCP 47 language identifier.
    public let translations: [String: DedicationTranslationDocument]
    /// Whether the dedication receives featured presentation treatment.
    public let isFeatured: Bool
    /// Public display placements.
    public let placements: [DedicationPlacement]
    /// Optional first eligible display instant.
    public let startDate: Date?
    /// Optional last eligible display instant.
    public let endDate: Date?
    /// Nonnegative primary display order.
    public let sortOrder: Int
    /// Resolved server timestamp of the latest publication.
    public let publishedAt: Date

    /// Creates a minimal public projection from an active dedication.
    public init(
        dedication: Dedication,
        dedicationType: DedicationType,
        publishedAt: Date
    ) throws {
        guard dedication.isActive, dedicationType.isActive else {
            throw FirestoreSchemaError.inactiveContent
        }
        guard dedication.typeId == dedicationType.id else {
            throw FirestoreSchemaError.dedicationTypeMismatch(
                expected: dedication.typeId.value,
                actual: dedicationType.id.value
            )
        }
        self.schemaVersion = FirestoreSchema.publishedVersion
        self.typeId = dedication.typeId.value
        self.typeTitles = FirestoreDocumentMapping.localizedStrings(
            from: dedicationType.localizedTitles
        )
        self.translations = FirestoreDocumentMapping.translations(from: dedication.translations)
        self.isFeatured = dedication.isFeatured
        self.placements = dedication.placements.sorted { $0.rawValue < $1.rawValue }
        self.startDate = dedication.startDate
        self.endDate = dedication.endDate
        self.sortOrder = dedication.sortOrder
        self.publishedAt = publishedAt
    }

    /// Verifies that this public projection is supported by the current SDK.
    public func validateSchemaVersion() throws {
        guard schemaVersion == FirestoreSchema.publishedVersion else {
            throw FirestoreSchemaError.unsupportedPublishedSchemaVersion(schemaVersion)
        }
    }

    /// Converts this public document and its path-derived IDs into a domain projection.
    public func domainValue(
        id: DedicationID,
        applicationId: ApplicationID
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
