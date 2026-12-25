/// One title field of the type editor.
public struct DedicationTypeTitle: Identifiable, Equatable, Sendable {
    /// The language tag.
    public let language: String
    /// The title in that language, possibly empty.
    public var text: String

    /// The language identifies the field.
    public var id: String {
        language
    }
}
