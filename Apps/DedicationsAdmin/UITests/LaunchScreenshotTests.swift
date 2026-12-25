import XCTest

/// Launches the app and keeps a screenshot of the first screen in each presentation.
final class LaunchScreenshotTests: XCTestCase {
    @MainActor
    func testSignInScreenInEnglish() {
        captureSignInScreen(language: "en", locale: "en_US", appearance: .light)
    }

    @MainActor
    func testSignInScreenInHebrew() {
        captureSignInScreen(language: "he", locale: "he_IL", appearance: .light)
    }

    @MainActor
    func testSignInScreenInHebrewDarkMode() {
        captureSignInScreen(language: "he", locale: "he_IL", appearance: .dark)
    }

    @MainActor
    private func captureSignInScreen(
        language: String,
        locale: String,
        appearance: XCUIDevice.Appearance
    ) {
        XCUIDevice.shared.appearance = appearance
        let app = XCUIApplication()
        app.launchArguments = ["-AppleLanguages", "(\(language))", "-AppleLocale", locale]
        app.launch()

        XCTAssertTrue(app.textFields.firstMatch.waitForExistence(timeout: 60))

        let attachment = XCTAttachment(screenshot: app.screenshot())
        attachment.name = "sign-in-\(language)-\(appearance == .dark ? "dark" : "light")"
        attachment.lifetime = .keepAlways
        add(attachment)
    }
}
