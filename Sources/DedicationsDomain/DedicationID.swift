/// A stable identifier for a dedication.
public struct DedicationID: Codable, Hashable, Sendable {
    /// The identifier's persisted representation.
    public let value: String

    /// Creates a dedication identifier from a stable ASCII key.
    public init(_ value: String) throws {
        try DomainValidation.validateIdentifier(value, field: "dedicationId")
        self.value = value
    }

    /// Decodes and validates a stable dedication identifier.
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
