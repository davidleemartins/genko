import XCTest

/// File → Move To… must show its panel. David saw "Cannot display the move panel" on his Mac.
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
        app.launchArguments += ["-ApplePersistenceIgnoreState", "YES", "-showPreview", "NO"]
        app.launch()
        defer { app.terminate() }

        let window = app.windows.firstMatch
        XCTAssertTrue(window.waitForExistence(timeout: 20), "The document's window didn't open")

        let fileMenu = app.menuBars.menuBarItems["File"]
        fileMenu.click()
        let moveItem = fileMenu.menuItems.matching(NSPredicate(format: "title BEGINSWITH 'Move To'")).firstMatch
        XCTAssertTrue(moveItem.waitForExistence(timeout: 5), "File menu has no Move To… item")
        moveItem.click()

        let panel = window.sheets.firstMatch
        let appeared = panel.waitForExistence(timeout: 10)
        let errorAlert = app.staticTexts.matching(NSPredicate(format: "value CONTAINS 'Cannot display'")).firstMatch
        XCTAssertFalse(errorAlert.exists, "Move To… showed an error instead of its panel")
        XCTAssertTrue(appeared, "Move To… didn't show its panel")
        XCTAssertTrue(panel.buttons["Move"].waitForExistence(timeout: 5), "The panel has no Move button")

        // Go to the destination folder and move the document there.
        panel.typeKey("g", modifierFlags: [.command, .shift])
        panel.typeText(destination.path + "\n")
        panel.buttons["Move"].click()

        let moved = destination.appendingPathComponent("move-test.md")
        let deadline = Date().addingTimeInterval(10)
        while !FileManager.default.fileExists(atPath: moved.path), Date() < deadline {
            RunLoop.current.run(until: Date().addingTimeInterval(0.25))
        }
        XCTAssertTrue(FileManager.default.fileExists(atPath: moved.path), "The document wasn't moved")
        XCTAssertFalse(FileManager.default.fileExists(atPath: copy.path), "The original file is still there")
    }
}
