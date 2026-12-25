/// Public fields stored at `publishedDedicationTypes/{typeId}`.
public struct PublishedDedicationTypeDocument: Codable, Equatable, Sendable {
    /// Published document contract version.
    public let schemaVersion: Int
    /// Localized type titles keyed by normalized BCP 47 language identifier.
    public let localizedTitles: [String: String]
    /// Nonnegative administrator-defined display order.
    public let sortOrder: Int
}
