import DedicationsDomain

/// Firestore representation of one localized dedication value.
public struct DedicationTranslationDocument: Codable, Equatable, Sendable {
    /// Localized dedication title.
    public let title: String
    /// Localized person or subject name.
    public let name: String
    /// Optional localized supporting text.
    public let description: String?

    /// Creates a Firestore translation from a validated domain value.
    public init(translation: DedicationTranslation) {
        self.title = translation.title
        self.name = translation.name
        self.description = translation.description
    }

    /// Converts the document representation into a validated domain value.
    public func domainValue() throws -> DedicationTranslation {
        try DedicationTranslation(title: title, name: name, description: description)
    }
}
