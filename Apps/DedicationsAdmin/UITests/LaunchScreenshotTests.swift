import UIKit
import XCTest

/// Launches the app, checks how the first screen is presented and keeps a screenshot of it.
final class LaunchScreenshotTests: XCTestCase {
    @MainActor
    func testSignInScreenInEnglish() throws {
        try captureSignInScreen(language: "en", locale: "en_US", appearance: .light)
    }

    @MainActor
    func testSignInScreenInHebrew() throws {
        try captureSignInScreen(language: "he", locale: "he_IL", appearance: .light)
    }

    @MainActor
    func testSignInScreenInHebrewDarkMode() throws {
        try captureSignInScreen(language: "he", locale: "he_IL", appearance: .dark)
    }

    @MainActor
    private func captureSignInScreen(
        language: String,
        locale: String,
        appearance: XCUIDevice.Appearance
    ) throws {
        XCUIDevice.shared.appearance = appearance
        let app = XCUIApplication()
        app.launchArguments = ["-AppleLanguages", "(\(language))", "-AppleLocale", locale]
        app.launch()

        XCTAssertTrue(app.textFields.firstMatch.waitForExistence(timeout: 60))

        // The whole display, so that a letterboxed app is visible in the attachment.
        let screenshot = XCUIScreen.main.screenshot()
        let attachment = XCTAttachment(screenshot: screenshot)
        attachment.name = "sign-in-\(language)-\(appearance == .dark ? "dark" : "light")"
        attachment.lifetime = .keepAlways
        add(attachment)

        let windowSize = app.windows.firstMatch.frame.size
        XCTAssertEqual(windowSize.width, screenshot.image.size.width, accuracy: 1)
        XCTAssertEqual(windowSize.height, screenshot.image.size.height, accuracy: 1)

        let brightness = try averageBrightness(of: screenshot.image)
        if appearance == .dark {
            XCTAssertLessThan(brightness, 0.4, "The screen did not switch to Dark Mode")
        } else {
            XCTAssertGreaterThan(brightness, 0.6, "The screen is not in Light Mode")
        }
    }

    /// Mean gray level of the image, from 0 (black) to 1 (white).
    private func averageBrightness(of image: UIImage) throws -> Double {
        let source = try XCTUnwrap(image.cgImage)
        let side = 64
        var pixels = [UInt8](repeating: 0, count: side * side)
        try pixels.withUnsafeMutableBytes { buffer in
            let context = try XCTUnwrap(
                CGContext(
                    data: buffer.baseAddress,
                    width: side,
                    height: side,
                    bitsPerComponent: 8,
                    bytesPerRow: side,
                    space: CGColorSpaceCreateDeviceGray(),
                    bitmapInfo: CGImageAlphaInfo.none.rawValue
                )
            )
            context.draw(source, in: CGRect(x: 0, y: 0, width: side, height: side))
        }
        return Double(pixels.reduce(0) { $0 + Int($1) }) / Double(pixels.count * 255)
    }
}
