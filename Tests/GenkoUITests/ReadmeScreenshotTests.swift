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
            .appendingPathComponent("TestFixtures/Lorem Ipsum.md")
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
        save(shot(of: window), name: "editor-and-preview")
        // Where the preview sits in the window, for the workflow to draw the
        // rendered preview into (screenshots leave the web page blank there).
        // The web view reports its whole page height, so the visible height
        // comes from the editor's scroll view, which sits beside it.
        let editorArea = window.scrollViews.firstMatch.frame
        let visible = CGRect(x: preview.frame.minX, y: editorArea.minY, width: preview.frame.width, height: editorArea.height)
        let pane = visible.offsetBy(dx: -window.frame.minX, dy: -window.frame.minY).integral
        let frame = XCTAttachment(string: "\(Int(pane.minX)) \(Int(pane.minY)) \(Int(pane.width)) \(Int(pane.height))")
        frame.name = "preview-frame"
        frame.lifetime = .keepAlways
        add(frame)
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
        save(shot(of: window), name: "focus-mode-dark")
    }

    /// The editor alone, in the sepia theme.
    func testReadmeSepia() throws {
        let app = launch(theme: "sepia")
        defer { app.terminate() }
        let window = try editorWindow(app)
        Thread.sleep(forTimeInterval: 2)
        save(shot(of: window), name: "editor-sepia")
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
            // Spelling marks would underline most of the lorem ipsum.
            "-continuousSpellChecking", "NO",
            "-grammarChecking", "NO",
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

    /// The window cut out of a picture of the whole screen. A window's own
    /// screenshot leaves the preview's web page blank, and the screen's doesn't.
    private func shot(of window: XCUIElement) -> NSImage {
        let screen = XCUIScreen.main.screenshot().image
        guard let full = screen.cgImage(forProposedRect: nil, context: nil, hints: nil) else {
            return window.screenshot().image
        }
        let scale = CGFloat(full.width) / screen.size.width
        let frame = window.frame
        let rect = CGRect(x: frame.minX * scale, y: frame.minY * scale,
                          width: frame.width * scale, height: frame.height * scale).integral
        guard let cropped = full.cropping(to: rect) else { return window.screenshot().image }
        return NSImage(cgImage: cropped, size: frame.size)
    }

    private func save(_ image: NSImage, name: String) {
        guard let cgImage = image.cgImage(forProposedRect: nil, context: nil, hints: nil),
              let png = NSBitmapImageRep(cgImage: cgImage).representation(using: .png, properties: [:]) else {
            XCTFail("Couldn't make a PNG of \(name)")
            return
        }
        let attachment = XCTAttachment(data: png, uniformTypeIdentifier: "public.png")
        attachment.name = name
        attachment.lifetime = .keepAlways
        add(attachment)
    }
}
