import DedicationsDomain
import Foundation

extension DedicationText {
    /// Everything on a dedication as one sentence, for VoiceOver.
    public var spokenSentence: String {
        [typeTitle, title, name, details].compactMap(\.self).joined(separator: ", ")
    }

    /// Whether the text is read from right to left.
    public var isRightToLeft: Bool {
        Locale.Language(identifier: language.value).characterDirection == .rightToLeft
    }
}
