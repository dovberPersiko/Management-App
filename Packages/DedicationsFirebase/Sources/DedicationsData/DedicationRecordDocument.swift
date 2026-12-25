import DedicationsDomain
import Foundation

/// Firestore fields stored at `apps/{appId}/dedications/{dedicationId}`.
public struct DedicationRecordDocument: Codable, Equatable, Sendable {
    /// The stored publication state.
    public let status: PublicationStatus
    /// The version the administrator is editing.
    public let draft: DedicationContentDocument
    /// The version that was published last, if any.
    public let published: DedicationContentDocument?
    /// Nonnegative display position.
    public let sortOrder: Int
    /// Present only while the record is soft-deleted.
    public let deletedAt: Date?
    /// Advances with every content or state change.
    public let revision: Int
    /// Resolved creation server timestamp.
    public let createdAt: Date
    /// Resolved modification server timestamp.
    public let updatedAt: Date

    /// Creates a document from a domain record.
    public init(record: DedicationRecord) {
        self.status = record.status
        self.draft = DedicationContentDocument(content: record.draft)
        self.published = record.published.map(DedicationContentDocument.init)
        self.sortOrder = record.sortOrder
        self.deletedAt = record.deletedAt
        self.revision = record.revision
        self.createdAt = record.createdAt
        self.updatedAt = record.updatedAt
    }

    /// Converts the document and its path-derived IDs into a domain record.
    public func domainValue(
        id: DedicationID,
        applicationId: ApplicationID
    ) throws -> DedicationRecord {
        try DedicationRecord(
            id: id,
            applicationId: applicationId,
            status: status,
            draft: draft.domainValue(),
            published: published?.domainValue(),
            sortOrder: sortOrder,
            deletedAt: deletedAt,
            createdAt: createdAt,
            updatedAt: updatedAt,
            revision: revision
        )
    }
}
