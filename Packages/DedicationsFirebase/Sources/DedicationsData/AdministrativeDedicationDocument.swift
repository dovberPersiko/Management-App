import DedicationsDomain
import Foundation

/// Firestore fields stored at `apps/{appId}/dedications/{dedicationId}`.
public struct AdministrativeDedicationDocument: Codable, Equatable, Sendable {
    /// Stable dynamic dedication type identifier.
    public let typeId: String
    /// Localized content keyed by normalized BCP 47 language identifier.
    public let translations: [String: DedicationTranslationDocument]
    /// Whether the dedication receives featured presentation treatment.
    public let isFeatured: Bool
    /// Raw placement identifiers.
    public let placements: [DedicationPlacement]
    /// Whether the dedication is eligible for publication.
    public let isActive: Bool
    /// Optional first eligible display instant.
    public let startDate: Date?
    /// Optional last eligible display instant.
    public let endDate: Date?
    /// Nonnegative primary display order.
    public let sortOrder: Int
    /// Resolved creation server timestamp.
    public let createdAt: Date
    /// Resolved modification server timestamp.
    public let updatedAt: Date

    /// Creates an administrative document from a domain dedication.
    public init(dedication: Dedication) {
        self.typeId = dedication.typeId.value
        self.translations = FirestoreDocumentMapping.translations(from: dedication.translations)
        self.isFeatured = dedication.isFeatured
        self.placements = dedication.placements.sorted { $0.rawValue < $1.rawValue }
        self.isActive = dedication.isActive
        self.startDate = dedication.startDate
        self.endDate = dedication.endDate
        self.sortOrder = dedication.sortOrder
        self.createdAt = dedication.createdAt
        self.updatedAt = dedication.updatedAt
    }

    /// Converts the document and path-derived IDs into a domain dedication.
    public func domainValue(id: DedicationID, applicationId: ApplicationID) throws -> Dedication {
        try Dedication(
            id: id,
            applicationId: applicationId,
            typeId: DedicationTypeID(typeId),
            translations: FirestoreDocumentMapping.domainTranslations(from: translations),
            isFeatured: isFeatured,
            placements: Set(placements),
            isActive: isActive,
            startDate: startDate,
            endDate: endDate,
            sortOrder: sortOrder,
            createdAt: createdAt,
            updatedAt: updatedAt
        )
    }
}
