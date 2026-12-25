#if DEBUG
    import SwiftUI

    /// Lets UI tests choose the appearance with the `-UITestAppearance` launch argument.
    ///
    /// `XCUIDevice.appearance` can be ignored when the tests run through `xcodebuild`, so the
    /// tests pass the appearance to the app. Without the argument the system setting applies.
    enum UITestAppearance {
        static var colorScheme: ColorScheme? {
            switch UserDefaults.standard.string(forKey: "UITestAppearance") {
            case "dark": .dark
            case "light": .light
            default: nil
            }
        }
    }
#endif
