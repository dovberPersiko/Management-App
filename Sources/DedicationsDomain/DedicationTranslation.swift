/// Localized text for one dedication in one language.
public struct DedicationTranslation: Codable, Equatable, Sendable {
    /// Maximum title length accepted by Firestore.
    public static let maximumTitleLength = 200
    /// Maximum person or subject name length accepted by Firestore.
    public static let maximumNameLength = 200
    /// Maximum optional description length accepted by Firestore.
    public static let maximumDescriptionLength = 2_000

    /// The localized heading displayed for the dedication.
    public let title: String
    /// The localized person or subject name.
    public let name: String
    /// Optional localized supporting text.
    public let description: String?

    /// Creates validated localized dedication text.
    public init(title: String, name: String, description: String? = nil) throws {
        try DomainValidation.requireBoundedNonBlank(
            title,
            maximumLength: Self.maximumTitleLength,
            field: "translation.title"
        )
        try DomainValidation.requireBoundedNonBlank(
            name,
            maximumLength: Self.maximumNameLength,
            field: "translation.name"
        )
        if let description {
            try DomainValidation.requireBoundedNonBlank(
                description,
                maximumLength: Self.maximumDescriptionLength,
                field: "translation.description"
            )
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
