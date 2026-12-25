import DedicationsDomain
import Foundation

extension DedicationType {
    /// The title for an interface language, falling back to Hebrew, English, then any other.
    public func title(for locale: Locale) -> String {
        let interface: String? = locale.language.languageCode?.identifier
        for language in [interface, "he", "en"].compactMap(\.self) {
            if let match = localizedTitles.first(where: { $0.key.value == language }) {
                return match.value
            }
        }
        return localizedTitles.min { $0.key < $1.key }?.value ?? id.value
    }
}
