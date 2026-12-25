/// Everything public about one application, as it was at one refresh.
public struct PublishedContent: Codable, Equatable, Sendable {
    /// The application's languages and presentation.
    public let application: PublishedApplication
    /// Changes with every change to the public types. Only compare it.
    public let catalogRevision: String
    /// The public type catalog.
    public let types: [PublishedType]
    /// Published dedications, each with the titles that `types` holds for its type.
    public let dedications: [PublishedDedication]

    /// Creates a snapshot, taking every dedication's type titles from `types`.
    public init(
        application: PublishedApplication,
        catalogRevision: String,
        types: [PublishedType],
        dedications: [PublishedDedication]
    ) throws {
        let titles = Dictionary(
            types.map { ($0.id, $0.localizedTitles) }, uniquingKeysWith: { first, _ in first })
        self.application = application
        self.catalogRevision = catalogRevision
        self.types = types
        self.dedications = try dedications.map { try $0.withTypeTitles(titles[$0.typeId] ?? [:]) }
    }
}
