import AppKit
import XCTest

/// File → Export through the real save panel, File → Print… and Edit → Copy as HTML.
final class ExportMenuTests: XCTestCase {
    private var app: XCUIApplication!
    private var folder: URL!
    private var file: URL!

    override func setUpWithError() throws {
        continueAfterFailure = false
        SystemAlert.reportFirstSighting("before", name)
        folder = FileManager.default.temporaryDirectory.appendingPathComponent("GenkoExportMenu-\(UUID().uuidString)")
        try FileManager.default.createDirectory(at: folder.appendingPathComponent("Out"), withIntermediateDirectories: true)
        file = folder.appendingPathComponent("export-test.md")
        try FileManager.default.copyItem(at: MenuTests.sample, to: file)
    }

    override func tearDownWithError() throws {
        SystemAlert.reportFirstSighting("after", name)
        app?.terminate()
        try? FileManager.default.removeItem(at: folder)
    }

    private func launch(preview: Bool = false) {
        app = XCUIApplication()
        app.launchEnvironment["GENKO_OPEN_FILE"] = file.path
        app.launchArguments += ["-ApplePersistenceIgnoreState", "YES", "-NSQuitAlwaysKeepsWindows", "NO"]
        app.launchEnvironment["GENKO_TEST_DEFAULTS"] = "theme=light;showPreview=\(preview ? "YES" : "NO");previewLayout=sideBySide;focusMode=NO"
        app.launch()
        XCTAssertTrue(app.windows.firstMatch.waitForExistence(timeout: 20), "The document's window didn't open")
        XCTAssertTrue(app.windows.firstMatch.textViews.firstMatch.waitForExistence(timeout: 10), "The editor didn't appear")
    }

    private func choose(_ path: String...) {
        var container = app.menuBars.menuBarItems[path[0]]
        container.click()
        for (index, title) in path.dropFirst().enumerated() {
            let item = container.menuItems[title].firstMatch
            XCTAssertTrue(item.waitForExistence(timeout: 5), "No menu item \(path.prefix(index + 2).joined(separator: " → "))")
            if index == path.count - 2 {
                XCTAssertTrue(item.isEnabled, "\(path.joined(separator: " → ")) is disabled")
                // A submenu takes a moment to open after its parent is hovered,
                // and a click before then is lost.
                if index > 0 && !waitUntilHittable(item) {
                    container.hover()
                    XCTAssertTrue(waitUntilHittable(item), "\(path.joined(separator: " → ")) never became clickable")
                }
                item.click()
            } else {
                item.hover()
                container = item
            }
        }
    }

    private func waitUntilHittable(_ element: XCUIElement, timeout: TimeInterval = 5) -> Bool {
        let deadline = Date().addingTimeInterval(timeout)
        while Date() < deadline {
            if element.exists && element.isHittable { return true }
            Thread.sleep(forTimeInterval: 0.2)
        }
        return false
    }

    private func waitForFile(_ url: URL, timeout: TimeInterval = 30) -> Data? {
        let deadline = Date().addingTimeInterval(timeout)
        while Date() < deadline {
            if let data = try? Data(contentsOf: url), !data.isEmpty {
                // Give the writer a moment to finish.
                Thread.sleep(forTimeInterval: 0.5)
                return try? Data(contentsOf: url)
            }
            Thread.sleep(forTimeInterval: 0.25)
        }
        return nil
    }

    func testEveryExportFormatWritesAFile() throws {
        launch()
        let cases: [(title: String, ext: String, magic: String, basic: Bool)] = [
            ("HTML…", "html", "<!doctype html>", false),
            ("PDF…", "pdf", "%PDF", false),
            ("Word (basic formatting)…", "docx", "PK", true),
            ("Rich Text (basic formatting)…", "rtf", "{\\rtf", true),
            ("OpenDocument Text (basic formatting)…", "odt", "PK", true),
        ]
        let out = folder.appendingPathComponent("Out")
        for test in cases {
            choose("File", "Export", test.title)
            let export = app.windows.buttons["Export"].firstMatch
            XCTAssertTrue(export.waitForExistence(timeout: 10), "Export → \(test.title) showed no save panel")
            if test.basic {
                let note = app.staticTexts.matching(NSPredicate(format: "value BEGINSWITH 'Basic formatting' OR label BEGINSWITH 'Basic formatting'")).firstMatch
                XCTAssertTrue(note.waitForExistence(timeout: 5), "Export → \(test.title) doesn't say it keeps basic formatting")
            }
            app.typeKey("g", modifierFlags: [.command, .shift])
            app.typeText(out.path + "\n")
            Thread.sleep(forTimeInterval: 1)
            export.click()

            let written = out.appendingPathComponent("export-test.\(test.ext)")
            let data = waitForFile(written)
            XCTAssertNotNil(data, "Export → \(test.title) wrote no file at \(written.path)")
            let prefix = String(decoding: (data ?? Data()).prefix(test.magic.utf8.count), as: UTF8.self)
            XCTAssertEqual(prefix, test.magic, "Export → \(test.title) didn't write a .\(test.ext) file")
            let alert = app.sheets.staticTexts.matching(NSPredicate(format: "value CONTAINS 'couldn' OR label CONTAINS 'couldn'")).firstMatch
            XCTAssertFalse(alert.exists, "Export → \(test.title) showed an error")
            // Let the save panel finish closing before the next export opens one.
            expectation(for: NSPredicate(format: "exists == false"), evaluatedWith: export)
            waitForExpectations(timeout: 10)
        }
        let html = try String(contentsOf: out.appendingPathComponent("export-test.html"), encoding: .utf8)
        XCTAssertTrue(html.contains("A Quiet Place to Write"), "The exported HTML has no text")
    }

    func testExportWorksWithThePreviewFocused() throws {
        launch(preview: true)
        let preview = app.windows.firstMatch.webViews.firstMatch
        XCTAssertTrue(preview.waitForExistence(timeout: 10), "The preview didn't appear")
        preview.click()
        choose("File", "Export", "PDF…")
        let export = app.windows.buttons["Export"].firstMatch
        XCTAssertTrue(export.waitForExistence(timeout: 10), "Export → PDF… showed no save panel with the preview focused")
        app.windows.buttons["Cancel"].firstMatch.clickIfExists()
        expectation(for: NSPredicate(format: "exists == false"), evaluatedWith: export)
        waitForExpectations(timeout: 10)
    }

    func testPrintShowsThePrintPanel() throws {
        launch()
        choose("File", "Print…")
        let cancel = app.windows.sheets.buttons["Cancel"].firstMatch
        let panel = cancel.waitForExistence(timeout: 20) ? cancel : app.dialogs.buttons["Cancel"].firstMatch
        XCTAssertTrue(panel.waitForExistence(timeout: 5), "File → Print… showed no print panel")
        panel.click()
        expectation(for: NSPredicate(format: "exists == false"), evaluatedWith: panel)
        waitForExpectations(timeout: 10)
        // The CI Mac has no printers, and cancelling its print panel leaves a
        // system alert over the screen that would block the tests after this one.
        if let alert = SystemAlert.dismiss(waitingUpTo: 3) {
            print("warning: closed a system alert left after File → Print…: \(alert)")
        }
    }

    func testCopyAsHTMLPutsHTMLOnTheClipboard() throws {
        launch()
        NSPasteboard.general.clearContents()
        choose("Edit", "Copy as HTML")
        var copied = ""
        let deadline = Date().addingTimeInterval(5)
        while Date() < deadline {
            copied = NSPasteboard.general.string(forType: .string) ?? ""
            if !copied.isEmpty { break }
            Thread.sleep(forTimeInterval: 0.25)
        }
        XCTAssertTrue(copied.contains("<h1>A Quiet Place to Write</h1>"), "Copy as HTML copied: \(copied.prefix(200))")
    }
}
