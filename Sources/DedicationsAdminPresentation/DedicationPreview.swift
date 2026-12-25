import DedicationsDomain

/// What a reader of one language would see of a dedication.
public struct DedicationPreview: Equatable, Sendable {
    /// The type's label, or `nil` when it is hidden, missing, or only repeats the heading.
    public let typeTitle: String?
    /// The heading.
    public let title: String
    /// The person or subject.
    public let name: String
    /// The supporting text, unless there is none or the application hides it.
    public let details: String?
    /// The language the text is in.
    public let language: LanguageIdentifier
}
