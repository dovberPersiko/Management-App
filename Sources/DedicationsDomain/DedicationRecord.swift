import Foundation

/// The administrative record of a dedication: a working draft, the last published version, and
/// the state that applies to the record as a whole.
///
/// Records change only through the methods below, which enforce the status transitions.
public struct DedicationRecord: Codable, Identifiable, Equatable, Sendable {
    /// The dedication's stable identifier.
    public let id: DedicationID
    /// The application that owns this dedication.
    public let applicationId: ApplicationID
    /// The stored publication state.
    public private(set) var status: PublicationStatus
    /// The version the administrator is editing.
    public private(set) var draft: DedicationContent
    /// The version that was published last, if any.
    public private(set) var published: DedicationContent?
    /// Nonnegative display position. Reordering does not require publishing.
    public private(set) var sortOrder: Int
    /// When the record was soft-deleted, or `nil` when it is not deleted.
    public private(set) var deletedAt: Date?
    /// The instant when the record was created.
    public let createdAt: Date
    /// The instant when the record was last changed.
    public private(set) var updatedAt: Date
    /// Advances when content or state changes, so that a stale write can be refused.
    /// Reordering does not advance it.
    public private(set) var revision: Int

    /// Recreates a stored record.
    public init(
        id: DedicationID,
        applicationId: ApplicationID,
        status: PublicationStatus,
        draft: DedicationContent,
        published: DedicationContent?,
        sortOrder: Int,
        deletedAt: Date?,
        createdAt: Date,
        updatedAt: Date,
        revision: Int
    ) throws {
        guard revision >= 0 else {
            throw DomainValidationError.negativeCount(field: "dedication.revision", value: revision)
        }
        if published == nil, status == .published || status == .unpublished {
            throw DomainValidationError.publishedVersionMissing(status)
        }
        try DomainValidation.validateSortOrder(sortOrder)
        try DomainValidation.validateAuditDates(createdAt: createdAt, updatedAt: updatedAt)
        if let deletedAt {
            try DomainValidation.validateAuditDates(createdAt: createdAt, updatedAt: deletedAt)
        }

        self.id = id
        self.applicationId = applicationId
        self.status = status
        self.draft = draft
        self.published = published
        self.sortOrder = sortOrder
        self.deletedAt = deletedAt
        self.createdAt = createdAt
        self.updatedAt = updatedAt
        self.revision = revision
    }

    /// Creates a record that has never been published.
    public init(
        newDraft draft: DedicationContent,
        id: DedicationID,
        applicationId: ApplicationID,
        sortOrder: Int,
        createdAt: Date
    ) throws {
        try self.init(
            id: id,
            applicationId: applicationId,
            status: .draft,
            draft: draft,
            published: nil,
            sortOrder: sortOrder,
            deletedAt: nil,
            createdAt: createdAt,
            updatedAt: createdAt,
            revision: 0
        )
    }

    /// Decodes and validates a record.
    public init(from decoder: any Decoder) throws {
        let container = try decoder.container(keyedBy: CodingKeys.self)
        try self.init(
            id: container.decode(DedicationID.self, forKey: .id),
            applicationId: container.decode(ApplicationID.self, forKey: .applicationId),
            status: container.decode(PublicationStatus.self, forKey: .status),
            draft: container.decode(DedicationContent.self, forKey: .draft),
            published: container.decodeIfPresent(DedicationContent.self, forKey: .published),
            sortOrder: container.decode(Int.self, forKey: .sortOrder),
            deletedAt: container.decodeIfPresent(Date.self, forKey: .deletedAt),
            createdAt: container.decode(Date.self, forKey: .createdAt),
            updatedAt: container.decode(Date.self, forKey: .updatedAt),
            revision: container.decode(Int.self, forKey: .revision)
        )
    }

    /// The version of this record that a write is based on.
    public var reference: DedicationRecordReference {
        DedicationRecordReference(applicationId: applicationId, id: id, revision: revision)
    }

    /// The content that belongs in the public collection, or `nil` when nothing may be public.
    ///
    /// A future start date does not exclude content: clients receive it early and hide it until
    /// then (decision D3).
    public var publicContent: DedicationContent? {
        status == .published && deletedAt == nil ? published : nil
    }

    /// Whether the draft differs from the version published last.
    public var hasUnpublishedChanges: Bool {
        published.map { $0 != draft } ?? false
    }

    /// Replaces the draft. The public version does not change.
    public func editingDraft(_ newDraft: DedicationContent, at date: Date) throws -> Self {
        try changing(at: date) { $0.draft = newDraft }
    }

    /// Publishes the draft, which needs text in the application's default language.
    public func publishing(in application: Application, at date: Date) throws -> Self {
        try application.validate(content: draft, of: applicationId)
        return try transitioning(to: .published, at: date) { $0.published = $0.draft }
    }

    /// Withdraws the public version, keeping it for later.
    public func unpublishing(at date: Date) throws -> Self {
        try transitioning(to: .unpublished, at: date)
    }

    /// Retires the dedication.
    public func archiving(at date: Date) throws -> Self {
        try transitioning(to: .archived, at: date)
    }

    /// Returns an archived dedication to draft. It must be published again to become public.
    public func unarchiving(at date: Date) throws -> Self {
        try transitioning(to: .draft, at: date)
    }

    /// Moves the dedication to a new display position.
    public func reordering(to newSortOrder: Int, at date: Date) throws -> Self {
        try DomainValidation.validateSortOrder(newSortOrder)
        var copy = try changing(at: date) { $0.sortOrder = newSortOrder }
        copy.revision = revision
        return copy
    }

    /// Soft-deletes the record. Its status is kept for a later restore.
    public func deleting(at date: Date) throws -> Self {
        try changing(at: date) { $0.deletedAt = max(date, $0.createdAt) }
    }

    /// Restores a soft-deleted record. A published record comes back unpublished, so that
    /// restoring never makes content public by itself.
    public func restoringDeleted(at date: Date) throws -> Self {
        guard deletedAt != nil else {
            throw DomainValidationError.dedicationNotDeleted
        }
        var copy = self
        copy.deletedAt = nil
        if copy.status == .published {
            copy.status = .unpublished
        }
        copy.updatedAt = max(date, updatedAt)
        copy.revision += 1
        return copy
    }

    private func transitioning(
        to next: PublicationStatus,
        at date: Date,
        _ apply: (inout Self) -> Void = { _ in }
    ) throws -> Self {
        let current = status
        return try changing(at: date) { record in
            record.status = next
            apply(&record)
        } validating: {
            guard current.canTransition(to: next) else {
                throw DomainValidationError.forbiddenStatusTransition(from: current, to: next)
            }
        }
    }

    /// Applies a change to a record that is not deleted.
    private func changing(
        at date: Date,
        _ apply: (inout Self) -> Void,
        validating: () throws -> Void = {}
    ) throws -> Self {
        guard deletedAt == nil else {
            throw DomainValidationError.dedicationDeleted
        }
        try validating()
        var copy = self
        apply(&copy)
        copy.updatedAt = max(date, updatedAt)
        copy.revision += 1
        return copy
    }
}
