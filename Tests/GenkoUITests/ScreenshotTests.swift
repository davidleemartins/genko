import XCTest

/// Opens the sample document and saves screenshots of the window, one per theme.
/// CI uploads them so the layout can be checked by eye.
final class ScreenshotTests: XCTestCase {
    override func setUpWithError() throws {
        continueAfterFailure = false
    }

    private var sampleFile: String {
        URL(fileURLWithPath: #filePath)
            .deletingLastPathComponent()
            .deletingLastPathComponent()
            .deletingLastPathComponent()
            .appendingPathComponent("TestFixtures/sample.md")
            .path
    }

    func testEditorLight() throws { try capture(theme: "light") }
    func testEditorDark() throws { try capture(theme: "dark") }
    func testEditorSepia() throws { try capture(theme: "sepia") }

    private func capture(theme: String) throws {
        let app = XCUIApplication()
        app.launchEnvironment["GENKO_OPEN_FILE"] = sampleFile
        app.launchArguments += ["-ApplePersistenceIgnoreState", "YES", "-theme", theme, "-showWordCount", "YES"]
        app.launch()
        defer { app.terminate() }

        let window = app.windows.firstMatch
        XCTAssertTrue(window.waitForExistence(timeout: 20), "The sample document's window didn't open")
        let text = window.textViews.firstMatch
        XCTAssertTrue(text.waitForExistence(timeout: 10), "The editor didn't appear")
        // Give styling and the word count a moment to settle.
        Thread.sleep(forTimeInterval: 2)

        save(window.screenshot(), name: "editor-\(theme)")
    }

    private func save(_ screenshot: XCUIScreenshot, name: String) {
        let attachment = XCTAttachment(screenshot: screenshot)
        attachment.name = name
        attachment.lifetime = .keepAlways
        add(attachment)

        if let directory = ProcessInfo.processInfo.environment["GENKO_SCREENSHOT_DIR"] {
            let folder = URL(fileURLWithPath: directory)
            try? FileManager.default.createDirectory(at: folder, withIntermediateDirectories: true)
            try? screenshot.pngRepresentation.write(to: folder.appendingPathComponent("\(name).png"))
        }
    }
}
