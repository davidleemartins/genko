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

    func testPreviewSideBySideLight() throws { try capturePreview(theme: "light") }
    func testPreviewSideBySideDark() throws { try capturePreview(theme: "dark") }

    func testFocusModeLight() throws { try capture(theme: "light", name: "focus-sentence-light", extra: ["-focusMode", "YES", "-focusUnit", "sentence"]) }
    func testFocusModeParagraphDark() throws { try capture(theme: "dark", name: "focus-paragraph-dark", extra: ["-focusMode", "YES", "-focusUnit", "paragraph"]) }

    private func launch(theme: String, extra: [String] = []) -> XCUIApplication {
        let app = XCUIApplication()
        app.launchEnvironment["GENKO_OPEN_FILE"] = sampleFile
        app.launchArguments += [
            "-ApplePersistenceIgnoreState", "YES",
            "-theme", theme,
            "-showWordCount", "YES",
            "-showPreview", "NO",
            "-previewLayout", "sideBySide",
            "-previewSplitFraction", "0.5",
            "-focusMode", "NO",
            "-typewriterScrolling", "NO",
        ] + extra
        app.launch()
        return app
    }

    private func capture(theme: String, name: String? = nil, extra: [String] = []) throws {
        let app = launch(theme: theme, extra: extra)
        defer { app.terminate() }

        let window = app.windows.firstMatch
        XCTAssertTrue(window.waitForExistence(timeout: 20), "The sample document's window didn't open")
        let text = window.textViews.firstMatch
        XCTAssertTrue(text.waitForExistence(timeout: 10), "The editor didn't appear")
        // Give styling and the word count a moment to settle.
        Thread.sleep(forTimeInterval: 2)

        save(window.screenshot(), name: name ?? "editor-\(theme)")
    }

    /// Turns the preview on with its shortcut, side by side, and saves the window.
    private func capturePreview(theme: String) throws {
        let app = launch(theme: theme)
        defer { app.terminate() }

        let window = app.windows.firstMatch
        XCTAssertTrue(window.waitForExistence(timeout: 20), "The sample document's window didn't open")
        XCTAssertTrue(window.textViews.firstMatch.waitForExistence(timeout: 10), "The editor didn't appear")

        window.typeKey("p", modifierFlags: [.command, .option])
        let preview = window.webViews.firstMatch
        if !preview.waitForExistence(timeout: 5) {
            // Fall back to the menu if the shortcut didn't reach the window.
            app.menuBars.menuBarItems["View"].click()
            app.menuItems["Show Preview"].click()
        }
        XCTAssertTrue(preview.waitForExistence(timeout: 10), "The preview didn't appear")
        XCTAssertTrue(window.textViews.firstMatch.exists, "The editor should stay beside the preview")
        let heading = preview.staticTexts["A Quiet Place to Write"]
        XCTAssertTrue(heading.waitForExistence(timeout: 15), "The preview didn't show the document")
        XCTAssertLessThan(window.textViews.firstMatch.frame.maxX, preview.frame.minX + 4,
                          "The editor should be on the left and the preview on the right")
        // Let math, the image and fonts finish.
        Thread.sleep(forTimeInterval: 3)

        save(window.screenshot(), name: "preview-side-by-side-\(theme)")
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
