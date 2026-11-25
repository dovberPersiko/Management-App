/// A stable identifier for an application managed by the system.
public struct ApplicationID: Codable, Hashable, Sendable {
    /// The identifier's persisted representation.
    public let value: String

    /// Creates an application identifier from a stable ASCII key.
    public init(_ value: String) throws {
        try DomainValidation.validateIdentifier(value, field: "applicationId")
        self.value = value
    }

    /// Decodes and validates a stable application identifier.
    public init(from decoder: any Decoder) throws {
        let container = try decoder.singleValueContainer()
        try self.init(container.decode(String.self))
    }

    /// Encodes the identifier as a single string.
    public func encode(to encoder: any Encoder) throws {
        var container = encoder.singleValueContainer()
        try container.encode(value)
    }
}
