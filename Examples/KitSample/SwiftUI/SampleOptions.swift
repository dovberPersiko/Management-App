import Foundation
import SwiftUI

/// Chosen with launch arguments, such as `-language en -style card -dark YES -largest YES`.
struct SampleOptions {
    let language: String
    let style: String
    let isDark: Bool
    let usesLargestText: Bool

    init(defaults: UserDefaults) {
        language = defaults.string(forKey: "language") ?? "he"
        style = defaults.string(forKey: "style") ?? "plain"
        isDark = defaults.bool(forKey: "dark")
        usesLargestText = defaults.bool(forKey: "largest")
    }
}
