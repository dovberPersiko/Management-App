import XCTest

/// Signing in and out, against the sample authentication of Debug builds.
final class SignInUITests: XCTestCase {
    override func setUp() {
        continueAfterFailure = false
    }

    @MainActor
    func testSigningInOpensTheAppAndSigningOutReturns() {
        let app = launch(signedIn: false)
        signIn(app, email: "admin@example.com", password: "correct-password")

        let settings = app.tabBars.buttons["Settings"]
        XCTAssertTrue(settings.waitForExistence(timeout: 30))
        dismissPasswordSavingPrompt(app)
        settings.tap()
        app.buttons["Sign Out"].tap()

        XCTAssertTrue(app.textFields["Email"].waitForExistence(timeout: 30))
        XCTAssertFalse(app.tabBars.firstMatch.exists)
    }

    @MainActor
    func testWrongPasswordIsExplained() {
        let app = launch(signedIn: false)
        signIn(app, email: "admin@example.com", password: "wrong-password")

        expectText("The email or password is incorrect.", in: app)
        XCTAssertFalse(app.tabBars.firstMatch.exists)
    }

    @MainActor
    func testInvalidInputIsExplained() {
        let app = launch(signedIn: false)
        XCTAssertTrue(app.textFields["Email"].waitForExistence(timeout: 60))
        XCTAssertFalse(app.buttons["Sign In"].isEnabled, "Empty fields can be submitted")

        signIn(app, email: "not-an-email", password: "correct-password")

        expectText("Enter a valid email address.", in: app)
        XCTAssertFalse(app.tabBars.firstMatch.exists)
    }

    @MainActor
    func testAccountWithoutAGrantIsRefused() {
        let app = launch(signedIn: false)
        signIn(app, email: "guest@example.com", password: "correct-password")

        expectText("This account is not authorized to administer dedications.", in: app)
        XCTAssertFalse(app.tabBars.firstMatch.exists)
    }

    @MainActor
    func testReturningAdministratorIsNotAskedToSignIn() {
        let app = launch(signedIn: true)

        XCTAssertTrue(app.tabBars.buttons["Dashboard"].waitForExistence(timeout: 60))
        XCTAssertFalse(app.textFields["Email"].exists)
    }

    @MainActor
    func testReturningAdministratorWithoutAConnectionCanRetry() {
        let app = launch(signedIn: true, restoreOffline: true)
        expectText("Can’t reach the server", in: app)
        XCTAssertFalse(app.textFields["Email"].exists)

        app.buttons["Try Again"].tap()

        XCTAssertTrue(app.tabBars.buttons["Dashboard"].waitForExistence(timeout: 30))
    }

    /// Every control and error must have a description that VoiceOver can read.
    @MainActor
    func testSignInScreenDescribesEveryElement() throws {
        let errors = [
            "en": "Enter a valid email address.", "he": "הזינו כתובת דוא״ל תקינה.",
        ]
        for (language, error) in errors {
            let app = launch(signedIn: false, language: language)
            signIn(app, email: "not-an-email", password: "correct-password")
            expectText(error, in: app)
            try app.performAccessibilityAudit(for: .sufficientElementDescription)
            app.terminate()
        }
    }

    @MainActor
    private func launch(
        signedIn: Bool,
        restoreOffline: Bool = false,
        language: String = "en"
    ) -> XCUIApplication {
        let app = XCUIApplication()
        app.launchArguments = [
            "-AppleLanguages", "(\(language))",
            "-AppleLocale", language == "he" ? "he_IL" : "en_US",
            "-UITestSignedIn", signedIn ? "YES" : "NO",
            "-UITestRestoreOffline", restoreOffline ? "YES" : "NO",
        ]
        app.launch()
        return app
    }

    /// Submits with the keyboard, so that the button does not have to be scrolled into view.
    @MainActor
    private func signIn(_ app: XCUIApplication, email: String, password: String) {
        let emailField = app.textFields.firstMatch
        XCTAssertTrue(emailField.waitForExistence(timeout: 60))
        emailField.tap()
        emailField.typeText(email)
        let passwordField = app.secureTextFields.firstMatch
        passwordField.tap()
        passwordField.typeText(password + "\n")
    }

    /// iOS can offer to save the password after a sign-in.
    @MainActor
    private func dismissPasswordSavingPrompt(_ app: XCUIApplication) {
        let springboard = XCUIApplication(bundleIdentifier: "com.apple.springboard")
        for notNow in [app.buttons["Not Now"], springboard.buttons["Not Now"]]
        where notNow.waitForExistence(timeout: 3) {
            notNow.tap()
        }
    }

    @MainActor
    private func expectText(_ text: String, in app: XCUIApplication) {
        let element = app.staticTexts.matching(NSPredicate(format: "label CONTAINS %@", text))
        XCTAssertTrue(element.firstMatch.waitForExistence(timeout: 30), "Missing: \(text)")
    }
}
