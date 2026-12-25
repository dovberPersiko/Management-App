import XCTest

/// Opens every section of the signed-in app on sample data and keeps a screenshot of each.
final class SectionScreenshotTests: XCTestCase {
    override func setUp() {
        continueAfterFailure = false
    }

    @MainActor
    func testEverySectionOpensInEnglish() {
        openEverySection(
            language: "en",
            locale: "en_US",
            titles: ["Dashboard", "Applications", "Dedications", "Dedication Types", "Settings"],
            tabs: ["Dashboard", "Applications", "Dedications", "Types", "Settings"]
        )
    }

    @MainActor
    func testEverySectionOpensInHebrew() {
        openEverySection(
            language: "he",
            locale: "he_IL",
            titles: ["לוח בקרה", "יישומים", "הקדשות", "סוגי הקדשות", "הגדרות"],
            tabs: ["לוח בקרה", "יישומים", "הקדשות", "סוגים", "הגדרות"]
        )
    }

    @MainActor
    func testRetryRecoversAfterTheConnectionReturns() {
        let app = launch(language: "en", locale: "en_US", isOffline: true)
        XCTAssertTrue(app.staticTexts["Can’t reach the server"].waitForExistence(timeout: 60))
        keepScreenshot(named: "offline-en")

        app.buttons["Try Again"].tap()

        // A labeled row is read as one element, label and value together.
        let count = app.descendants(matching: .any)
            .matching(NSPredicate(format: "label CONTAINS %@", "Active applications"))
        XCTAssertTrue(count.firstMatch.waitForExistence(timeout: 30))
    }

    @MainActor
    private func openEverySection(
        language: String,
        locale: String,
        titles: [String],
        tabs: [String]
    ) {
        let app = launch(language: language, locale: locale, isOffline: false)
        let names = ["dashboard", "applications", "dedications", "types", "settings"]
        for (name, (tab, title)) in zip(names, zip(tabs, titles)) {
            let button = app.tabBars.buttons[tab]
            XCTAssertTrue(button.waitForExistence(timeout: 60), "No tab named \(tab)")
            button.tap()
            XCTAssertTrue(
                app.navigationBars[title].waitForExistence(timeout: 30),
                "The section \(title) did not open"
            )
            keepScreenshot(named: "section-\(name)-\(language)")
        }
    }

    @MainActor
    private func launch(language: String, locale: String, isOffline: Bool) -> XCUIApplication {
        let app = XCUIApplication()
        app.launchArguments = [
            "-AppleLanguages", "(\(language))",
            "-AppleLocale", locale,
            "-UITestSignedIn", "YES",
            "-UITestOffline", isOffline ? "YES" : "NO",
        ]
        app.launch()
        return app
    }

    @MainActor
    private func keepScreenshot(named name: String) {
        let attachment = XCTAttachment(screenshot: XCUIScreen.main.screenshot())
        attachment.name = name
        attachment.lifetime = .keepAlways
        add(attachment)
    }
}
