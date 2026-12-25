import XCTest

/// Each variant appears, and is kept as a screenshot to look over.
final class KitSampleUITests: XCTestCase {
    override func setUp() {
        continueAfterFailure = false
    }

    @MainActor
    func testHebrewPlain() {
        // VoiceOver reads the whole dedication as one sentence.
        show(
            name: "kit-hebrew-plain", arguments: [],
            reading: "לעילוי נשמת, לזכר יקירנו, ישראל ישראלי, תהא נשמתו צרורה בצרור החיים")
    }

    @MainActor
    func testEnglishCardInDarkMode() {
        show(
            name: "kit-english-card-dark",
            arguments: ["-language", "en", "-style", "card", "-dark", "YES"],
            reading: "Israel Israeli")
    }

    @MainActor
    func testAnAppsOwnStyle() {
        show(name: "kit-own-style", arguments: ["-style", "serif"], reading: "ישראל ישראלי")
    }

    @MainActor
    func testHebrewAtTheLargestTextSize() {
        show(
            name: "kit-hebrew-largest", arguments: ["-largest", "YES"], reading: "ישראל ישראלי")
    }

    @MainActor
    private func show(name: String, arguments: [String], reading text: String) {
        let app = XCUIApplication()
        app.launchArguments = arguments
        app.launch()

        // A dedication is one element, so the name is part of its label.
        let row = app.descendants(matching: .any)
            .matching(NSPredicate(format: "label CONTAINS %@", text)).firstMatch
        XCTAssertTrue(row.waitForExistence(timeout: 30))

        let attachment = XCTAttachment(screenshot: app.screenshot())
        attachment.name = name
        attachment.lifetime = .keepAlways
        add(attachment)
    }
}
