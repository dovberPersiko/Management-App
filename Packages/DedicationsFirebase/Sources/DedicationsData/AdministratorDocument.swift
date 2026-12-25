import DedicationsDomain
import Foundation

/// Firestore fields stored at `admins/{userId}`.
public struct AdministratorDocument: Codable, Equatable, Sendable {
    /// Authorization role interpreted by Firestore Security Rules.
    public let role: AdministratorRole
    /// Whether this administrator record grants access.
    public let isActive: Bool
    /// Resolved creation server timestamp.
    public let createdAt: Date
    /// Resolved modification server timestamp.
    public let updatedAt: Date

    /// Creates an administrator authorization record.
    public init(
        role: AdministratorRole,
        isActive: Bool,
        createdAt: Date,
        updatedAt: Date
    ) {
        self.role = role
        self.isActive = isActive
        self.createdAt = createdAt
        self.updatedAt = updatedAt
    }
}
