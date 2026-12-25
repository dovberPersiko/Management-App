import Foundation

/// Supported administrator authorization roles.
public enum AdministratorRole: String, Codable, Equatable, Sendable {
    /// Full dedication administration access.
    case administrator
}

/// An administrator grant. Grants are created only by project owners, never by a client.
public struct Administrator: Codable, Identifiable, Equatable, Sendable {
    /// The authentication provider's stable user identifier.
    public let id: String
    /// The granted role.
    public let role: AdministratorRole
    /// Whether the grant currently gives access.
    public let isActive: Bool
    /// The instant when the grant was created.
    public let createdAt: Date
    /// The instant when the grant was last changed.
    public let updatedAt: Date

    /// Creates a validated administrator grant.
    public init(
        id: String,
        role: AdministratorRole,
        isActive: Bool,
        createdAt: Date,
        updatedAt: Date
    ) throws {
        try DomainValidation.requireNonBlank(id, field: "administrator.id")
        try DomainValidation.validateAuditDates(createdAt: createdAt, updatedAt: updatedAt)

        self.id = id
        self.role = role
        self.isActive = isActive
        self.createdAt = createdAt
        self.updatedAt = updatedAt
    }

    /// Decodes and validates an administrator grant.
    public init(from decoder: any Decoder) throws {
        let container = try decoder.container(keyedBy: CodingKeys.self)
        try self.init(
            id: container.decode(String.self, forKey: .id),
            role: container.decode(AdministratorRole.self, forKey: .role),
            isActive: container.decode(Bool.self, forKey: .isActive),
            createdAt: container.decode(Date.self, forKey: .createdAt),
            updatedAt: container.decode(Date.self, forKey: .updatedAt)
        )
    }
}
