import DedicationsDomain
import Foundation

/// Firestore fields stored at `dedicationTypes/{typeId}`.
public struct DedicationTypeDocument: Codable, Equatable, Sendable {
    /// Localized type titles keyed by normalized BCP 47 language identifier.
    public let localizedTitles: [String: String]
    /// Nonnegative administrator-defined display order.
    public let sortOrder: Int
    /// Whether administrators may assign this type.
    public let isActive: Bool
    /// Resolved creation server timestamp.
    public let createdAt: Date
    /// Resolved modification server timestamp.
    public let updatedAt: Date

    /// Creates a Firestore type document from a domain type and audit timestamps.
    public init(dedicationType: DedicationType, createdAt: Date, updatedAt: Date) {
        self.localizedTitles = FirestoreDocumentMapping.localizedStrings(
            from: dedicationType.localizedTitles
        )
        self.sortOrder = dedicationType.sortOrder
        self.isActive = dedicationType.isActive
        self.createdAt = createdAt
        self.updatedAt = updatedAt
    }

    /// Converts the document and path-derived ID into a domain dedication type.
    public func domainValue(id: DedicationTypeID) throws -> DedicationType {
        try DedicationType(
            id: id,
            localizedTitles: FirestoreDocumentMapping.domainLocalizedStrings(
                from: localizedTitles
            ),
            sortOrder: sortOrder,
            isActive: isActive
        )
    }
}
