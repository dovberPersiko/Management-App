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
        keepScreenshot("preview", of: app)

        // Every option can be changed.
        choose("Right to left", in: "Direction", showing: "By language", of: app)
        flip("Featured", in: app)
        flip("Dark appearance", in: app)
        choose("Accessibility", in: "Text size", showing: "Standard", of: app)
        keepScreenshot("preview-changed", of: app)

        choose("Opening screen", in: "Screen", showing: "Dedications list", of: app)
        XCTAssertTrue(
            app.staticTexts["The dedication is not shown on this screen."]
                .waitForExistence(timeout: 30))
        choose("Dedications list", in: "Screen", showing: "Opening screen", of: app)

        // Only English text was entered, so a Hebrew reader is shown the default language.
        choose("Hebrew", in: "Language", showing: "English", of: app)
        XCTAssertTrue(
            app.staticTexts["No text in this language, so English is shown."]
                .waitForExistence(timeout: 30))
        keepScreenshot("preview-fallback", of: app)
    }

    @MainActor
    func testChosenDatesSayWhichTimeZoneTheyUse() {
        let app = openNewDedication()
        flip("Set a start date", in: app)

        let note = app.staticTexts.matching(
            NSPredicate(format: "label BEGINSWITH %@", "Dates and times are in ")
        ).firstMatch
        scroll(to: note, in: app)
        keepScreenshot("schedule", of: app)
    }

    /// Picks `option` from the menu of the picker named `title`, which now shows `value`.
    @MainActor
    private func choose(
        _ option: String, in title: String, showing value: String, of app: XCUIApplication
    ) {
        let picker = app.buttons.matching(
            NSPredicate(format: "label CONTAINS %@ OR label == %@", title, value)
        ).firstMatch
        scroll(to: picker, in: app)
        picker.tap()
        let item = app.buttons[option].firstMatch
        XCTAssertTrue(item.waitForExistence(timeout: 30))
        item.tap()
    }

    @MainActor
    private func flip(_ title: String, in app: XCUIApplication) {
        let toggle = app.switches[title].firstMatch
        scroll(to: toggle, in: app)
        let before = toggle.value as? String
        // The row is one element, and the switch inside it is what reacts to a tap.
        let control = toggle.switches.firstMatch
        if control.exists {
            control.tap()
        } else {
            toggle.tap()
        }
        XCTAssertNotEqual(toggle.value as? String, before)
    }

    @MainActor
    private func scroll(to element: XCUIElement, in app: XCUIApplication) {
        // Down the form first, and then back up past where it started.
        for attempt in 0..<8 where !element.exists || !element.isHittable {
            if attempt < 3 {
                app.swipeUp()
            } else {
                app.swipeDown()
            }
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
