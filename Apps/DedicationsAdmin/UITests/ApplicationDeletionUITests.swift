import XCTest

/// Deleting applications, on the sample data of Debug builds.
final class ApplicationDeletionUITests: XCTestCase {
    override func setUp() {
        continueAfterFailure = false
    }

    @MainActor
    func testAnApplicationWithDedicationsCannotBeDeletedAndSaysWhy() {
        let app = openApplication(named: "Daily Wisdom")

        XCTAssertFalse(app.buttons["Delete Application"].isEnabled)
        let explanation = app.staticTexts.matching(
            NSPredicate(format: "label CONTAINS %@", "cannot be deleted"))
        XCTAssertTrue(explanation.firstMatch.exists)
    }

    @MainActor
    func testAnEmptyApplicationIsDeletedAfterConfirming() {
        let app = openApplication(named: "Community Prayers")

        app.buttons["Delete Application"].tap()
        let confirm = app.buttons["Delete"]
        XCTAssertTrue(confirm.waitForExistence(timeout: 30))
        confirm.tap()

        XCTAssertTrue(app.navigationBars["Applications"].waitForExistence(timeout: 30))
        XCTAssertFalse(app.staticTexts["Community Prayers"].exists)
        XCTAssertTrue(app.staticTexts["Daily Wisdom"].exists)
    }

    @MainActor
    private func openApplication(named name: String) -> XCUIApplication {
        let app = XCUIApplication()
        app.launchArguments = [
            "-AppleLanguages", "(en)",
            "-AppleLocale", "en_US",
            "-UITestSignedIn", "YES",
        ]
        app.launch()

        let tab = app.tabBars.buttons["Applications"]
        XCTAssertTrue(tab.waitForExistence(timeout: 60))
        tab.tap()
        // A row is read as one element that starts with the application's name.
        let row = app.buttons.matching(NSPredicate(format: "label CONTAINS %@", name)).firstMatch
        XCTAssertTrue(row.waitForExistence(timeout: 30), "No row for \(name)")
        row.tap()
        // The delete button is the last row, which a list creates only once it is near the screen.
        let delete = app.buttons["Delete Application"]
        XCTAssertTrue(app.buttons["Edit"].waitForExistence(timeout: 30), "No details for \(name)")
        for _ in 0..<3 where !delete.isHittable {
            app.swipeUp()
        }
        XCTAssertTrue(delete.exists)
        return app
    }
}
