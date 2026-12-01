import XCTest

/// File → Move To… must show Genko's folder chooser. The system Move panel fails on
/// David's Mac with ViewBridge error 14, though it works on the test Mac, so the
/// test checks that the panel is Genko's own.
final class MovePanelTests: XCTestCase {
    override func setUpWithError() throws {
        continueAfterFailure = false
    }

    func testMoveToShowsThePanel() throws {
        let fixture = URL(fileURLWithPath: #filePath)
            .deletingLastPathComponent()
            .deletingLastPathComponent()
            .deletingLastPathComponent()
            .appendingPathComponent("TestFixtures/sample.md")
        let folder = FileManager.default.temporaryDirectory
            .appendingPathComponent("GenkoMoveTest-\(UUID().uuidString)")
        try FileManager.default.createDirectory(at: folder, withIntermediateDirectories: true)
        let destination = folder.appendingPathComponent("Destination")
        try FileManager.default.createDirectory(at: destination, withIntermediateDirectories: true)
        let copy = folder.appendingPathComponent("move-test.md")
        try FileManager.default.copyItem(at: fixture, to: copy)
        defer { try? FileManager.default.removeItem(at: folder) }

        let app = XCUIApplication()
        app.launchEnvironment["GENKO_OPEN_FILE"] = copy.path
        app.launchArguments += ["-ApplePersistenceIgnoreState", "YES"]
        // With the preview showing and clicked, so Move To doesn't depend on the editor having focus.
        app.launchEnvironment["GENKO_TEST_DEFAULTS"] = "showPreview=YES;previewLayout=sideBySide;focusMode=NO"
        app.launch()
        defer { app.terminate() }

        let window = app.windows.firstMatch
        XCTAssertTrue(window.waitForExistence(timeout: 20), "The document's window didn't open")
        let preview = window.webViews.firstMatch
        XCTAssertTrue(preview.waitForExistence(timeout: 10), "The preview didn't appear")
        preview.click()

        let fileMenu = app.menuBars.menuBarItems["File"]
        fileMenu.click()
        let moveItem = fileMenu.menuItems.matching(NSPredicate(format: "title BEGINSWITH 'Move To'")).firstMatch
        XCTAssertTrue(moveItem.waitForExistence(timeout: 5), "File menu has no Move To… item")
        moveItem.click()

        // In a window, not the Touch Bar, which has a Move button too.
        let move = app.windows.buttons["Move"].firstMatch
        XCTAssertTrue(move.waitForExistence(timeout: 10), "Move To… didn't show a panel with a Move button")
        let errorAlert = app.staticTexts.matching(NSPredicate(format: "value CONTAINS 'Cannot display' OR value CONTAINS 'ViewBridge'")).firstMatch
        XCTAssertFalse(errorAlert.exists, "Move To… showed an error instead of its panel")
        let ours = app.staticTexts.matching(NSPredicate(format: "value BEGINSWITH 'Choose a folder to move' OR label BEGINSWITH 'Choose a folder to move'")).firstMatch
        XCTAssertTrue(ours.waitForExistence(timeout: 5), "Move To… showed the system Move panel, not Genko's folder chooser")

        // Go to the destination folder and move the document there.
        app.typeKey("g", modifierFlags: [.command, .shift])
        app.typeText(destination.path + "\n")
        Thread.sleep(forTimeInterval: 1)
        move.click()

        let moved = destination.appendingPathComponent("move-test.md")
        let deadline = Date().addingTimeInterval(10)
        while !FileManager.default.fileExists(atPath: moved.path), Date() < deadline {
            RunLoop.current.run(until: Date().addingTimeInterval(0.25))
        }
        XCTAssertTrue(FileManager.default.fileExists(atPath: moved.path), "The document wasn't moved")
        XCTAssertFalse(FileManager.default.fileExists(atPath: copy.path), "The original file is still there")
    }
}
