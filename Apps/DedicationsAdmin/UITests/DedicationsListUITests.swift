import XCTest

/// Managing the dedications list, on the sample data of Debug builds.
final class DedicationsListUITests: XCTestCase {
    override func setUp() {
        continueAfterFailure = false
    }

    @MainActor
    func testSearchingAndRestoringADeletedDedication() {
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
        // Applications are listed by name, so the one without sample dedications is first.
        let menu = app.buttons["dedications-application"]
        XCTAssertTrue(menu.waitForExistence(timeout: 30))
        menu.tap()
        app.buttons["Daily Wisdom"].tap()
        XCTAssertTrue(row("David Levi", in: app).waitForExistence(timeout: 30))

        // The field can start hidden above the list.
        let search = app.searchFields.firstMatch
        if !search.waitForExistence(timeout: 5) {
            app.swipeDown()
        }
        XCTAssertTrue(search.waitForExistence(timeout: 30))
        search.tap()
        search.typeText("Rivka")
        XCTAssertTrue(row("Rivka Mizrahi", in: app).waitForExistence(timeout: 30))
        XCTAssertTrue(row("David Levi", in: app).waitForNonExistence(timeout: 30))

        row("Rivka Mizrahi", in: app).swipeLeft()
        app.buttons["Delete"].firstMatch.tap()
        app.buttons["Move to Trash"].firstMatch.tap()

        let trash = row("Trash (1)", in: app)
        XCTAssertTrue(trash.waitForExistence(timeout: 30))
        trash.tap()
        let restore = app.buttons["Restore"]
        XCTAssertTrue(restore.waitForExistence(timeout: 30))
        restore.tap()
        XCTAssertTrue(app.staticTexts["The trash is empty."].waitForExistence(timeout: 30))
    }

    @MainActor
    private func row(_ text: String, in app: XCUIApplication) -> XCUIElement {
        app.buttons.matching(NSPredicate(format: "label CONTAINS %@", text)).firstMatch
    }
}
