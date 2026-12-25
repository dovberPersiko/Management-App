import XCTest

/// Creating and editing applications, on the sample data of Debug builds.
final class ApplicationEditorUITests: XCTestCase {
    override func setUp() {
        continueAfterFailure = false
    }

    @MainActor
    func testARefusedApplicationCanBeCorrectedAndSaved() {
        let app = openApplications()
        app.buttons["Add Application"].firstMatch.tap()
        type("daily-wisdom", into: "application-id", in: app)
        type("Morning Prayers", into: "application-name", in: app)
        type("com.example.morning", into: "application-bundle", in: app)
        type("en\n", into: "application-language", in: app)
        app.buttons["Save"].tap()

        let refusal = text("An application with this ID already exists.", in: app)
        for _ in 0..<5 where !refusal.exists {
            app.swipeUp()
        }
        XCTAssertTrue(refusal.waitForExistence(timeout: 30))

        // The form is still open with everything typed, so only the identifier is replaced.
        let identifier = app.textFields["application-id"]
        for _ in 0..<5 where !identifier.exists || !identifier.isHittable {
            app.swipeDown()
        }
        moveToEnd(of: identifier)
        identifier.typeText(
            String(repeating: XCUIKeyboardKey.delete.rawValue, count: "daily-wisdom".count)
                + "morning-prayers")
        app.buttons["Save"].tap()

        XCTAssertTrue(row("Morning Prayers", in: app).waitForExistence(timeout: 30))
    }

    @MainActor
    func testRenamingAnApplication() {
        let app = openApplications()
        let application = row("Daily Wisdom", in: app)
        XCTAssertTrue(application.waitForExistence(timeout: 30))
        application.tap()
        let edit = app.buttons["Edit"]
        XCTAssertTrue(edit.waitForExistence(timeout: 30))
        edit.tap()

        let name = app.textFields["application-name"]
        XCTAssertTrue(name.waitForExistence(timeout: 30))
        moveToEnd(of: name)
        name.typeText(" Online")
        app.buttons["Save"].tap()

        XCTAssertTrue(app.textFields["application-name"].waitForNonExistence(timeout: 30))
        XCTAssertTrue(
            text("Daily Wisdom Online", in: app).waitForExistence(timeout: 30))
    }

    @MainActor
    private func openApplications() -> XCUIApplication {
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
        return app
    }

    @MainActor
    private func type(_ text: String, into identifier: String, in app: XCUIApplication) {
        let field = app.textFields[identifier]
        XCTAssertTrue(field.waitForExistence(timeout: 30), "No field \(identifier)")
        for _ in 0..<3 where !field.isHittable {
            app.swipeUp()
        }
        field.tap()
        field.typeText(text)
    }

    /// A tap near the end of the field leaves the cursor after the text.
    @MainActor
    private func moveToEnd(of field: XCUIElement) {
        field.coordinate(withNormalizedOffset: CGVector(dx: 0.95, dy: 0.5)).tap()
    }

    /// Any element that says `value`, since a row can be read as one element.
    @MainActor
    private func text(_ value: String, in app: XCUIApplication) -> XCUIElement {
        app.descendants(matching: .any)
            .matching(
                NSPredicate(format: "label CONTAINS %@ OR value CONTAINS %@", value, value)
            )
            .firstMatch
    }

    @MainActor
    private func row(_ name: String, in app: XCUIApplication) -> XCUIElement {
        app.buttons.matching(NSPredicate(format: "label CONTAINS %@", name)).firstMatch
    }
}
