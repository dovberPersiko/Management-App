/// How an application presents its dedications.
public struct PresentationSettings: Codable, Equatable, Sendable {
    /// Largest featured limit an application can set.
    public static let maximumFeaturedLimit = 20

    /// Shows everything and does not limit featured dedications.
    public static let standard = PresentationSettings()

    /// Whether the dedication type title is shown.
    public let showsTypeTitle: Bool
    /// Whether the optional description is shown.
    public let showsDescription: Bool
    /// Most featured dedications shown at once, or `nil` for no limit.
    public let featuredLimit: Int?

    private init() {
        showsTypeTitle = true
        showsDescription = true
        featuredLimit = nil
    }

    /// Creates validated settings.
    public init(showsTypeTitle: Bool, showsDescription: Bool, featuredLimit: Int?) throws {
        if let featuredLimit, !(1...Self.maximumFeaturedLimit).contains(featuredLimit) {
            throw DomainValidationError.invalidFeaturedLimit(featuredLimit)
        }
        self.showsTypeTitle = showsTypeTitle
        self.showsDescription = showsDescription
        self.featuredLimit = featuredLimit
    }

    /// Decodes and validates settings.
    public init(from decoder: any Decoder) throws {
        let container = try decoder.container(keyedBy: CodingKeys.self)
        try self.init(
            showsTypeTitle: container.decode(Bool.self, forKey: .showsTypeTitle),
            showsDescription: container.decode(Bool.self, forKey: .showsDescription),
            featuredLimit: container.decodeIfPresent(Int.self, forKey: .featuredLimit)
        )
    }
}
