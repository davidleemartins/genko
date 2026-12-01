import AppKit
import XCTest

/// Focus mode must leave no dimmed text behind when it's turned off.
/// David saw the text stay grey after turning it off.
final class FocusModeTests: XCTestCase {
    override func setUpWithError() throws {
        continueAfterFailure = false
    }

    func testTurningFocusModeOffRestoresTheText() throws {
        let sample = URL(fileURLWithPath: #filePath)
            .deletingLastPathComponent()
            .deletingLastPathComponent()
            .deletingLastPathComponent()
            .appendingPathComponent("TestFixtures/sample.md")
        let app = XCUIApplication()
        app.launchEnvironment["GENKO_OPEN_FILE"] = sample.path
        app.launchArguments += [
            "-ApplePersistenceIgnoreState", "YES",
            "-theme", "light",
            "-showPreview", "NO",
            "-focusMode", "YES",
            "-focusUnit", "sentence",
            "-typewriterScrolling", "NO",
        ]
        app.launch()
        defer { app.terminate() }

        let window = app.windows.firstMatch
        XCTAssertTrue(window.waitForExistence(timeout: 20), "The sample document's window didn't open")
        let text = window.textViews.firstMatch
        XCTAssertTrue(text.waitForExistence(timeout: 10), "The editor didn't appear")
        Thread.sleep(forTimeInterval: 2)
        let dimmedCount = darkPixels(in: text.screenshot())

        toggleFocusMode(app)
        Thread.sleep(forTimeInterval: 1)
        let shot = text.screenshot()
        add(XCTAttachment(screenshot: shot))
        let restoredCount = darkPixels(in: shot)

        XCTAssertGreaterThan(restoredCount, dimmedCount * 3,
                             "After focus mode is off, the text should be dark again (\(dimmedCount) → \(restoredCount) dark pixels)")
    }

    func testFocusModeHidesThePreviewUntilItsOff() throws {
        let sample = URL(fileURLWithPath: #filePath)
            .deletingLastPathComponent()
            .deletingLastPathComponent()
            .deletingLastPathComponent()
            .appendingPathComponent("TestFixtures/sample.md")
        let app = XCUIApplication()
        app.launchEnvironment["GENKO_OPEN_FILE"] = sample.path
        app.launchArguments += [
            "-ApplePersistenceIgnoreState", "YES",
            "-showPreview", "YES",
            "-previewLayout", "sideBySide",
            "-focusMode", "NO",
            "-typewriterScrolling", "NO",
        ]
        app.launch()
        defer { app.terminate() }

        let window = app.windows.firstMatch
        XCTAssertTrue(window.waitForExistence(timeout: 20), "The sample document's window didn't open")
        let preview = window.webViews.firstMatch
        XCTAssertTrue(preview.waitForExistence(timeout: 10), "The preview didn't appear")
        window.textViews.firstMatch.click()

        toggleFocusMode(app)
        expectation(for: NSPredicate(format: "exists == false"), evaluatedWith: preview)
        waitForExpectations(timeout: 5)
        XCTAssertTrue(window.textViews.firstMatch.exists, "Focus mode should keep the editor")

        toggleFocusMode(app)
        XCTAssertTrue(window.webViews.firstMatch.waitForExistence(timeout: 5), "The preview didn't come back after focus mode")
    }

    /// Uses the View menu, since a typed shortcut doesn't always reach the menu in UI tests.
    private func toggleFocusMode(_ app: XCUIApplication) {
        app.menuBars.menuBarItems["View"].click()
        let item = app.menuBars.menuBarItems["View"].menuItems["Focus Mode"]
        XCTAssertTrue(item.waitForExistence(timeout: 5), "View menu has no Focus Mode item")
        item.click()
    }

    /// Counts pixels dark enough to be undimmed text on the light theme.
    private func darkPixels(in screenshot: XCUIScreenshot) -> Int {
        guard let cgImage = screenshot.image.cgImage(forProposedRect: nil, context: nil, hints: nil) else { return 0 }
        let rep = NSBitmapImageRep(cgImage: cgImage)
        var count = 0
        for y in stride(from: 0, to: rep.pixelsHigh, by: 2) {
            for x in stride(from: 0, to: rep.pixelsWide, by: 2) {
                guard let color = rep.colorAt(x: x, y: y)?.usingColorSpace(.sRGB) else { continue }
                let luminance = 0.2126 * color.redComponent + 0.7152 * color.greenComponent + 0.0722 * color.blueComponent
                if luminance < 0.35 { count += 1 }
            }
        }
        return count
    }
}
