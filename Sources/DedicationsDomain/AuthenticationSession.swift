/// A Firebase-independent authenticated administrator session.
public struct AuthenticationSession: Codable, Identifiable, Equatable, Sendable {
    /// The authentication provider's stable user identifier.
    public let id: String
    /// The administrator's email address.
    public let email: String
    /// An optional administrator-facing display name.
    public let displayName: String?

    /// Creates a validated authentication session.
    public init(id: String, email: String, displayName: String? = nil) throws {
        try DomainValidation.requireNonBlank(id, field: "authenticationSession.id")
        try DomainValidation.requireNonBlank(email, field: "authenticationSession.email")
        if let displayName {
            try DomainValidation.requireNonBlank(
                displayName,
                field: "authenticationSession.displayName"
            )
        }

        self.id = id
        self.email = email
        self.displayName = displayName
    }

    /// Decodes and validates an authenticated administrator session.
    public init(from decoder: any Decoder) throws {
        let container = try decoder.container(keyedBy: CodingKeys.self)
        try self.init(
            id: container.decode(String.self, forKey: .id),
            email: container.decode(String.self, forKey: .email),
            displayName: container.decodeIfPresent(String.self, forKey: .displayName)
        )
    }
}
