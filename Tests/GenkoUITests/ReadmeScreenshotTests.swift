import XCTest

/// Takes the screenshots shown in the README, using a lorem ipsum sample.
/// The readme-screenshots workflow runs only these tests and commits the
/// pictures to docs/images.
final class ReadmeScreenshotTests: XCTestCase {
    override func setUpWithError() throws {
        continueAfterFailure = false
    }

    private var sampleFile: String {
        URL(fileURLWithPath: #filePath)
            .deletingLastPathComponent()
            .deletingLastPathComponent()
            .deletingLastPathComponent()
            .appendingPathComponent("TestFixtures/readme-sample.md")
            .path
    }

    /// The editor beside the live preview, in the light theme.
    func testReadmeEditorAndPreview() throws {
        let app = launch(theme: "light", showPreview: true)
        defer { app.terminate() }
        let window = try editorWindow(app)
        let preview = window.webViews.firstMatch
        if !preview.waitForExistence(timeout: 5) {
            window.typeKey("p", modifierFlags: [.command, .option])
        }
        XCTAssertTrue(preview.waitForExistence(timeout: 15), "The preview didn't appear")
        XCTAssertTrue(preview.staticTexts["Lorem Ipsum"].waitForExistence(timeout: 15), "The preview didn't show the sample")
        // Let math and fonts finish.
        Thread.sleep(forTimeInterval: 3)
        save(window.screenshot(), name: "editor-and-preview")
    }

    /// Focus mode on a paragraph, in the dark theme.
    func testReadmeFocusModeDark() throws {
        let app = launch(theme: "dark", extra: ["-focusMode", "YES", "-focusUnit", "paragraph"])
        defer { app.terminate() }
        let window = try editorWindow(app)
        let text = window.textViews.firstMatch
        text.click()
        text.typeKey(.upArrow, modifierFlags: .command)
        // From the heading, two lines down is the first paragraph.
        text.typeKey(.downArrow, modifierFlags: [])
        text.typeKey(.downArrow, modifierFlags: [])
        Thread.sleep(forTimeInterval: 2)
        save(window.screenshot(), name: "focus-mode-dark")
    }

    /// The editor alone, in the sepia theme.
    func testReadmeSepia() throws {
        let app = launch(theme: "sepia")
        defer { app.terminate() }
        let window = try editorWindow(app)
        Thread.sleep(forTimeInterval: 2)
        save(window.screenshot(), name: "editor-sepia")
    }

    private func launch(theme: String, showPreview: Bool = false, extra: [String] = []) -> XCUIApplication {
        let app = XCUIApplication()
        app.launchEnvironment["GENKO_OPEN_FILE"] = sampleFile
        app.launchArguments += [
            "-ApplePersistenceIgnoreState", "YES",
            "-theme", theme,
            "-showWordCount", "YES",
            "-showPreview", showPreview ? "YES" : "NO",
            "-previewLayout", "sideBySide",
            "-previewSplitFraction", "0.5",
            "-focusMode", "NO",
            "-typewriterScrolling", "NO",
            "-draftMode", "NO",
        ] + extra
        app.launch()
        return app
    }

    private func editorWindow(_ app: XCUIApplication) throws -> XCUIElement {
        let window = app.windows.firstMatch
        XCTAssertTrue(window.waitForExistence(timeout: 20), "The sample document's window didn't open")
        XCTAssertTrue(window.textViews.firstMatch.waitForExistence(timeout: 10), "The editor didn't appear")
        return window
    }

    private func save(_ screenshot: XCUIScreenshot, name: String) {
        let attachment = XCTAttachment(screenshot: screenshot)
        attachment.name = name
        attachment.lifetime = .keepAlways
        add(attachment)
        guard let directory = ProcessInfo.processInfo.environment["GENKO_SCREENSHOT_DIR"] else { return }
        let folder = URL(fileURLWithPath: directory)
        try? FileManager.default.createDirectory(at: folder, withIntermediateDirectories: true)
        try? screenshot.pngRepresentation.write(to: folder.appendingPathComponent("\(name).png"))
    }
}
