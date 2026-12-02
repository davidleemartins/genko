import XCTest

/// Checks that VoiceOver has a name for every control in a document window.
final class VoiceOverTests: XCTestCase {
    private var app: XCUIApplication!
    private var folder: URL!

    override func setUpWithError() throws {
        continueAfterFailure = false
        SystemAlert.reportFirstSighting("before", name)
        folder = FileManager.default.temporaryDirectory.appendingPathComponent("GenkoVoiceOver-\(UUID().uuidString)")
        try FileManager.default.createDirectory(at: folder, withIntermediateDirectories: true)
        let file = folder.appendingPathComponent("voiceover-test.md")
        try FileManager.default.copyItem(at: MenuTests.sample, to: file)
        app = XCUIApplication()
        app.launchEnvironment["GENKO_OPEN_FILE"] = file.path
        app.launchArguments += ["-ApplePersistenceIgnoreState", "YES", "-NSQuitAlwaysKeepsWindows", "NO"]
        app.launchEnvironment["GENKO_TEST_DEFAULTS"] = "theme=light;showWordCount=YES;showPreview=YES;previewLayout=sideBySide;focusMode=NO"
        app.launch()
        XCTAssertTrue(app.windows.firstMatch.waitForExistence(timeout: 20), "The document's window didn't open")
    }

    override func tearDownWithError() throws {
        SystemAlert.reportFirstSighting("after", name)
        app?.terminate()
        try? FileManager.default.removeItem(at: folder)
    }

    func testTheEditorAndPreviewHaveNames() {
        let window = app.windows.firstMatch
        XCTAssertTrue(window.textViews["Document text"].waitForExistence(timeout: 10), "The editor has no VoiceOver name")
        let preview = window.webViews.firstMatch
        XCTAssertTrue(preview.waitForExistence(timeout: 10), "The preview didn't appear")
        XCTAssertEqual(preview.label, "Preview", "The preview's VoiceOver name is wrong: \(preview.debugDescription)")
    }

    func testEveryToolbarButtonHasAName() {
        let toolbar = app.windows.firstMatch.toolbars.firstMatch
        XCTAssertTrue(toolbar.waitForExistence(timeout: 10), "The window has no toolbar")
        let names = ["Bold", "Italic", "Strikethrough", "Link", "Inline Code", "Block Quote",
                     "Bulleted List", "Numbered List", "Insert Table"]
        for name in names {
            XCTAssertTrue(toolbar.buttons[name].exists, "No toolbar button VoiceOver reads as \(name)")
        }
        let heading = toolbar.descendants(matching: .any)
            .matching(NSPredicate(format: "label == 'Heading' OR title == 'Heading'")).firstMatch
        XCTAssertTrue(heading.exists, "The Heading menu has no VoiceOver name. The toolbar holds: \(toolbar.debugDescription)")
        let unnamed = toolbar.buttons.allElementsBoundByIndex.filter { $0.label.isEmpty && $0.title.isEmpty }
        XCTAssertTrue(unnamed.isEmpty, "\(unnamed.count) toolbar buttons have no VoiceOver name")
    }

    func testTheStatusBarSaysWhatItShows() {
        let stat = app.windows.firstMatch.buttons["statusStat"]
        XCTAssertTrue(stat.waitForExistence(timeout: 10), "The status bar's count is missing")
        XCTAssertEqual(stat.label, "Statistics")
        let value = stat.value as? String ?? ""
        XCTAssertTrue(value.hasSuffix("words") || value.hasSuffix("word"), "VoiceOver reads the count as '\(value)'")
    }
}
