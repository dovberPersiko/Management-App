/// Localized text for one dedication in one language.
public struct DedicationTranslation: Codable, Equatable, Sendable {
    /// The localized heading displayed for the dedication.
    public let title: String
    /// The localized person or subject name.
    public let name: String
    /// Optional localized supporting text.
    public let description: String?

    /// Creates validated localized dedication text.
    public init(title: String, name: String, description: String? = nil) throws {
        try DomainValidation.requireNonBlank(title, field: "translation.title")
        try DomainValidation.requireNonBlank(name, field: "translation.name")
        if let description {
            try DomainValidation.requireNonBlank(description, field: "translation.description")
        }

        self.title = title
        self.name = name
        self.description = description
    }

    /// Decodes and validates localized dedication text.
    public init(from decoder: any Decoder) throws {
        let container = try decoder.container(keyedBy: CodingKeys.self)
        try self.init(
            title: container.decode(String.self, forKey: .title),
            name: container.decode(String.self, forKey: .name),
            description: container.decodeIfPresent(String.self, forKey: .description)
        )
    }
}
