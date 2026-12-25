import XCTest

/// Managing dedication types, on the sample data of Debug builds.
final class DedicationTypesUITests: XCTestCase {
    override func setUp() {
        continueAfterFailure = false
    }

    @MainActor
    func testAddingTheDefaultTypesAndANewOne() {
        let app = XCUIApplication()
        app.launchArguments = [
            "-AppleLanguages", "(en)",
            "-AppleLocale", "en_US",
            "-UITestSignedIn", "YES",
        ]
        app.launch()

        let tab = app.tabBars.buttons["Types"]
        XCTAssertTrue(tab.waitForExistence(timeout: 60))
        tab.tap()

        let addDefaults = app.buttons["Add Default Types"]
        XCTAssertTrue(addDefaults.waitForExistence(timeout: 30))
        addDefaults.tap()
        XCTAssertTrue(row("In merit of", in: app).waitForExistence(timeout: 30))

        app.buttons["Add Type"].tap()
        let title = app.textFields["type-title-en"]
        XCTAssertTrue(title.waitForExistence(timeout: 30))
        title.tap()
        title.typeText("In honor of")
        app.buttons["Save"].tap()

        XCTAssertTrue(row("In honor of", in: app).waitForExistence(timeout: 30))
    }

    /// A row is read as one button that starts with the type's title.
    @MainActor
    private func row(_ title: String, in app: XCUIApplication) -> XCUIElement {
        app.buttons.matching(NSPredicate(format: "label CONTAINS %@", title)).firstMatch
    }
}
