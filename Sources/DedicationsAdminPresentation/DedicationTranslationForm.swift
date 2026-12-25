import DedicationsDomain
import Foundation

/// The editable text of one language.
public struct DedicationTranslationForm: Identifiable, Equatable, Sendable {
    /// The language of these fields.
    public let language: LanguageIdentifier
    /// The heading, or empty to use the type's title.
    public var title: String
    /// The person or subject.
    public var name: String
    /// Optional supporting text.
    public var details: String

    /// The language identifies the fields.
    public var id: LanguageIdentifier {
        language
    }

    /// Whether nothing was entered for this language.
    public var isEmpty: Bool {
        [title, name, details].allSatisfy {
            $0.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty
        }
    }
}
