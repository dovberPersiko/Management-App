import Foundation

/// The dedications to show in one place at one moment, each list in display order.
public struct DedicationSelection: Equatable, Sendable {
    /// Nothing to show.
    public static let empty = DedicationSelection(featured: [], regular: [], nextChange: nil)

    /// Those to show prominently, up to the application's limit.
    public let featured: [DisplayedDedication]
    /// All the others, including featured ones over the limit.
    public let regular: [DisplayedDedication]
    /// When a dedication next starts or ends, so that a screen can select again, or `nil`.
    public let nextChange: Date?

    /// Whether there is nothing to show now.
    public var isEmpty: Bool {
        featured.isEmpty && regular.isEmpty
    }
}
