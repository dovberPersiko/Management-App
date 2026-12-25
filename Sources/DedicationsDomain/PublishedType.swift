/// The public part of a dedication type.
public struct PublishedType: Codable, Equatable, Sendable {
    /// The type's stable identifier.
    public let id: DedicationTypeID
    /// Titles by language.
    public let localizedTitles: [LanguageIdentifier: String]
    /// Administrator-defined display order.
    public let sortOrder: Int

    /// Creates the public part of a type.
    public init(
        id: DedicationTypeID,
        localizedTitles: [LanguageIdentifier: String],
        sortOrder: Int
    ) {
        self.id = id
        self.localizedTitles = localizedTitles
        self.sortOrder = sortOrder
    }

    /// Decodes a type.
    public init(from decoder: any Decoder) throws {
        let container = try decoder.container(keyedBy: CodingKeys.self)
        id = try container.decode(DedicationTypeID.self, forKey: .id)
        localizedTitles = try LanguageKeyed.decode(
            container.decode([String: String].self, forKey: .localizedTitles))
        sortOrder = try container.decode(Int.self, forKey: .sortOrder)
    }

    /// Encodes the titles as a keyed object.
    public func encode(to encoder: any Encoder) throws {
        var container = encoder.container(keyedBy: CodingKeys.self)
        try container.encode(id, forKey: .id)
        try container.encode(LanguageKeyed.encode(localizedTitles), forKey: .localizedTitles)
        try container.encode(sortOrder, forKey: .sortOrder)
    }

    private enum CodingKeys: String, CodingKey {
        case id
        case localizedTitles
        case sortOrder
    }
}
