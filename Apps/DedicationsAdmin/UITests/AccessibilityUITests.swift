import XCTest

/// VoiceOver descriptions, and the app at the largest text size, on the sample data of Debug
/// builds.
final class AccessibilityUITests: XCTestCase {
    override func setUp() {
        continueAfterFailure = false
    }

    /// Every control must have a description that VoiceOver can read.
    @MainActor
    func testEveryMainScreenDescribesItsElements() throws {
        let app = launch(language: "en", locale: "en_US")
        for tab in ["Dashboard", "Applications", "Types", "Settings", "Dedications"] {
            open(tab, in: app)
            try audit(app)
        }

        openNewDedication(addTitle: "Add Dedication", in: app)
        try audit(app)
        app.buttons["Cancel"].tap()

        open("Applications", in: app)
        app.buttons.matching(NSPredicate(format: "label CONTAINS %@", "Daily Wisdom"))
            .firstMatch.tap()
        XCTAssertTrue(app.buttons["Edit"].waitForExistence(timeout: 30))
        try audit(app)
        app.buttons["Edit"].tap()
        XCTAssertTrue(app.textFields["application-name"].waitForExistence(timeout: 30))
        try audit(app)
    }

    /// Right to left, in Dark Mode, at the largest text size: a dedication can still be written.
    @MainActor
    func testWritingInHebrewAtTheLargestTextSizeInDarkMode() throws {
        let app = launch(
            language: "he",
            locale: "he_IL",
            extra: [
                "-UITestAppearance", "dark",
                "-UIPreferredContentSizeCategoryName",
                "UICTContentSizeCategoryAccessibilityXXXL",
            ]
        )
        for (tab, name) in [
            ("לוח בקרה", "dashboard"), ("יישומים", "applications"), ("סוגים", "types"),
            ("הגדרות", "settings"), ("הקדשות", "dedications"),
        ] {
            open(tab, in: app)
            keepScreenshot("largest-dark-\(name)-he", of: app)
        }

        openNewDedication(addTitle: "הוספת הקדשה", in: app)
        keepScreenshot("largest-dark-editor-he", of: app)

        let name = app.textFields["dedication-name"]
        scroll(to: name, in: app)
        // Proof that the text size was applied: a field is far taller than usual.
        XCTAssertGreaterThan(name.frame.height, 40)
        name.tap()
        name.typeText("מרים פרץ\n")
        let publish = app.buttons["פרסום"]
        scroll(to: publish, in: app)
        keepScreenshot("largest-dark-editor-publish-he", of: app)
    }

    @MainActor
    private func launch(
        language: String, locale: String, extra: [String] = []
    ) -> XCUIApplication {
        let app = XCUIApplication()
        app.launchArguments =
            [
                "-AppleLanguages", "(\(language))",
                "-AppleLocale", locale,
                "-UITestSignedIn", "YES",
            ] + extra
        app.launch()
        return app
    }

    @MainActor
    private func open(_ tab: String, in app: XCUIApplication) {
        let button = app.tabBars.buttons[tab]
        XCTAssertTrue(button.waitForExistence(timeout: 60), "No tab named \(tab)")
        button.tap()
    }

    @MainActor
    private func openNewDedication(addTitle: String, in app: XCUIApplication) {
        let menu = app.buttons["dedications-application"]
        XCTAssertTrue(menu.waitForExistence(timeout: 30))
        menu.tap()
        app.buttons["Daily Wisdom"].tap()
        let add = app.buttons[addTitle].firstMatch
        XCTAssertTrue(add.waitForExistence(timeout: 30))
        add.tap()
        XCTAssertTrue(app.textFields["dedication-name"].waitForExistence(timeout: 30))
    }

    @MainActor
    private func audit(_ app: XCUIApplication) throws {
        try app.performAccessibilityAudit(for: .sufficientElementDescription)
    }

    @MainActor
    private func scroll(to element: XCUIElement, in app: XCUIApplication) {
        for _ in 0..<12 where !element.exists || !element.isHittable {
            app.swipeUp()
        }
        XCTAssertTrue(element.waitForExistence(timeout: 30))
    }

    @MainActor
    private func keepScreenshot(_ name: String, of app: XCUIApplication) {
        let attachment = XCTAttachment(screenshot: app.screenshot())
        attachment.name = name
        attachment.lifetime = .keepAlways
        add(attachment)
    }
}
