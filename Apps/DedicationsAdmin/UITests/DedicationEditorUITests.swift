import XCTest

/// Writing a dedication, on the sample data of Debug builds.
final class DedicationEditorUITests: XCTestCase {
    override func setUp() {
        continueAfterFailure = false
    }

    @MainActor
    func testPublishingANewDedication() {
        let app = openNewDedication()
        type("Miriam Peretz", into: "dedication-name", in: app)
        type("In memory of", into: "dedication-title", in: app)
        let publish = app.buttons["Publish"]
        // Further down the form, and built only once it is scrolled to.
        for _ in 0..<5 where !publish.exists || !publish.isHittable {
            app.swipeUp()
        }
        XCTAssertTrue(publish.waitForExistence(timeout: 30))
        publish.tap()

        XCTAssertTrue(row("Miriam Peretz", in: app).waitForExistence(timeout: 30))
    }

    @MainActor
    func testLeavingWithUnsavedTextAsksFirst() {
        let app = openNewDedication()
        type("Miriam Peretz", into: "dedication-name", in: app)

        app.buttons["Cancel"].tap()
        let discard = app.buttons["Discard Changes"]
        XCTAssertTrue(discard.waitForExistence(timeout: 30))
        discard.firstMatch.tap()

        XCTAssertTrue(app.buttons["Add Dedication"].waitForExistence(timeout: 30))
    }

    @MainActor
    func testUnsavedTextCanBePreviewed() {
        let app = openNewDedication()
        type("Miriam Peretz", into: "dedication-name", in: app)
        type("In memory of", into: "dedication-title", in: app)
        let preview = app.buttons["Preview"]
        for _ in 0..<5 where !preview.exists || !preview.isHittable {
            app.swipeUp()
        }
        XCTAssertTrue(preview.waitForExistence(timeout: 30))
        preview.tap()

        XCTAssertTrue(app.navigationBars["Preview"].waitForExistence(timeout: 30))
        // The card is read as one element.
        let card = app.descendants(matching: .any)
            .matching(NSPredicate(format: "label CONTAINS %@", "Miriam Peretz"))
        XCTAssertTrue(card.firstMatch.waitForExistence(timeout: 30))
    }

    @MainActor
    private func openNewDedication() -> XCUIApplication {
        let app = XCUIApplication()
        app.launchArguments = [
            "-AppleLanguages", "(en)",
            "-AppleLocale", "en_US",
            "-UITestSignedIn", "YES",
        ]
        app.launch()

        let tab = app.tabBars.buttons["Dedications"]
        XCTAssertTrue(tab.waitForExistence(timeout: 60))
        tab.tap()
        let menu = app.buttons["dedications-application"]
        XCTAssertTrue(menu.waitForExistence(timeout: 30))
        menu.tap()
        app.buttons["Daily Wisdom"].tap()
        XCTAssertTrue(row("David Levi", in: app).waitForExistence(timeout: 30))
        app.buttons["Add Dedication"].tap()
        return app
    }

    @MainActor
    private func type(_ text: String, into identifier: String, in app: XCUIApplication) {
        let field = app.textFields[identifier]
        XCTAssertTrue(field.waitForExistence(timeout: 30))
        field.tap()
        field.typeText(text)
    }

    @MainActor
    private func row(_ text: String, in app: XCUIApplication) -> XCUIElement {
        app.buttons.matching(NSPredicate(format: "label CONTAINS %@", text)).firstMatch
    }
}
