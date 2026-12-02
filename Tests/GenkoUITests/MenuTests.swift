import AppKit
import XCTest

/// Exercises every menu command, so a command that fails on a user's Mac
/// (like Move To did) shows up in CI instead.
final class MenuTests: XCTestCase {
    private var app: XCUIApplication!
    private var folder: URL!
    private var file: URL!

    override func setUpWithError() throws {
        continueAfterFailure = false
        SystemAlert.reportFirstSighting("before", name)
        folder = FileManager.default.temporaryDirectory.appendingPathComponent("GenkoMenuTests-\(UUID().uuidString)")
        try FileManager.default.createDirectory(at: folder, withIntermediateDirectories: true)
        file = folder.appendingPathComponent("menu-test.md")
        try FileManager.default.copyItem(at: Self.sample, to: file)
    }

    override func tearDownWithError() throws {
        SystemAlert.reportFirstSighting("after", name)
        app?.terminate()
        try? FileManager.default.removeItem(at: folder)
    }

    static var sample: URL {
        URL(fileURLWithPath: #filePath)
            .deletingLastPathComponent()
            .deletingLastPathComponent()
            .deletingLastPathComponent()
            .appendingPathComponent("TestFixtures/sample.md")
    }

    @discardableResult
    private func launch(_ extra: [String] = []) -> XCUIElement {
        app = XCUIApplication()
        app.launchEnvironment["GENKO_OPEN_FILE"] = file.path
        // System-wide capitalization and correction would add their own undo steps.
        app.launchArguments += ["-ApplePersistenceIgnoreState", "YES", "-NSQuitAlwaysKeepsWindows", "NO",
                                "-NSAutomaticCapitalizationEnabled", "NO", "-NSAutomaticSpellingCorrectionEnabled", "NO",
                                "-NSAutomaticPeriodSubstitutionEnabled", "NO"] + extra
        // Saved like the user's own settings, so the menus can change them.
        app.launchEnvironment["GENKO_TEST_DEFAULTS"] = [
            "theme=light", "showWordCount=YES", "showPreview=NO", "previewLayout=sideBySide",
            "focusMode=NO", "focusUnit=sentence", "typewriterScrolling=NO",
            "continuousSpellChecking=YES", "grammarChecking=YES",
        ].joined(separator: ";")
        app.launch()
        let window = app.windows.firstMatch
        XCTAssertTrue(window.waitForExistence(timeout: 20), "The document's window didn't open")
        XCTAssertTrue(editor.waitForExistence(timeout: 10), "The editor didn't appear")
        editor.click()
        return window
    }

    private var window: XCUIElement { app.windows.firstMatch }
    private var editor: XCUIElement { app.windows.firstMatch.textViews.firstMatch }
    private var editorText: String { editor.value as? String ?? "" }

    private func menu(_ name: String) -> XCUIElement { app.menuBars.menuBarItems[name] }

    /// Clicks a menu item by its title, through any submenus on the way.
    private func choose(_ path: String..., file: StaticString = #filePath, line: UInt = #line) {
        var container = menu(path[0])
        container.click()
        for (index, title) in path.dropFirst().enumerated() {
            // A title, or for AppKit's own items their action, such as "undo:".
            // "A|B" matches either, for items whose title changes.
            let options = title.components(separatedBy: "|")
            let item = container.menuItems.matching(NSPredicate(format: "title IN %@ OR identifier IN %@", options, options)).firstMatch
            XCTAssertTrue(item.waitForExistence(timeout: 5), "No menu item \(path.prefix(index + 2).joined(separator: " → ")). \(path[0]) has: \(titles(in: path[0]))", file: file, line: line)
            if index == path.count - 2 {
                XCTAssertTrue(item.isEnabled, "\(path.joined(separator: " → ")) is disabled", file: file, line: line)
                // A submenu takes a moment to open after its parent is hovered.
                if index > 0 && !waitUntilHittable(item) {
                    container.hover()
                    if !waitUntilHittable(item) {
                        XCTFail("\(path.joined(separator: " → ")) never became clickable. On screen: \(ScreenWindows.describe(at: item.frame))", file: file, line: line)
                    }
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
        return element.exists && element.isHittable
    }

    private func titles(in menuName: String) -> String {
        let items = menu(menuName).menus.firstMatch.children(matching: .menuItem).allElementsBoundByIndex
        return items.map { "\($0.title) [\($0.identifier)]" }.joined(separator: ", ")
    }

    /// Text in a sheet, dialog or alert that reads like an error. The editor's own
    /// text is one value of the text view, so it isn't matched here.
    private func visibleError() -> String? {
        let pattern = "(?i)(cannot|can.t be|couldn.t|could not|isn.t available|error|failed)"
        let containers = app.sheets.allElementsBoundByIndex + app.dialogs.allElementsBoundByIndex
        for container in containers {
            for text in container.staticTexts.allElementsBoundByIndex.prefix(50) {
                let value = (text.value as? String) ?? text.label
                if value.range(of: pattern, options: .regularExpression) != nil { return value }
            }
        }
        return nil
    }

    private func assertNoError(_ step: String, file: StaticString = #filePath, line: UInt = #line) {
        if let message = visibleError() {
            XCTFail("\(step) showed an error: \(message)", file: file, line: line)
        }
    }

    private func replaceText(with text: String) {
        editor.click()
        editor.typeKey("a", modifierFlags: .command)
        editor.typeText(text)
    }

    // MARK: Every item

    /// Clicks every enabled item in every menu and checks that none shows an
    /// error. Items that close, quit or start system services are left out.
    func testEveryMenuItemRunsWithoutAnError() throws {
        launch()
        let skipped: Set<String> = [
            "Quit Genko", "Close", "Close All", "Close Window", "Hide Genko", "Hide Others", "Show All",
            "Services", "Start Dictation…", "Emoji & Symbols", "AutoFill", "Writing Tools",
            "Revert To", "Revert to Saved", "Browse All Versions…", "Enter Full Screen", "Exit Full Screen",
            "Minimize", "Minimize All", "Zoom", "Zoom All", "Bring All to Front", "Merge All Windows",
            "Settings…", "Print…", "Page Setup…", "Delete",
            // The tab overview hides the window until it's closed; it's AppKit's own.
            "Show All Tabs",
        ]
        var problems: [String] = []
        var tried = 0
        for menuName in ["File", "Edit", "Format", "View", "Window", "Help"] {
            let bar = menu(menuName)
            guard bar.exists else { problems.append("No \(menuName) menu"); continue }
            bar.click()
            let titles = bar.menus.firstMatch.children(matching: .menuItem).allElementsBoundByIndex
                .filter { $0.isEnabled && !$0.title.isEmpty }
                .map(\.title)
            app.typeKey(.escape, modifierFlags: [])
            for title in titles where !skipped.contains(title) {
                bar.click()
                let item = bar.menus.firstMatch.children(matching: .menuItem)[title]
                // Hidden alternates, such as Save As… behind the Option key, aren't hittable.
                guard item.exists, item.isEnabled, item.isHittable else { app.typeKey(.escape, modifierFlags: []); continue }
                // Items with a submenu are opened, not run.
                if item.menus.firstMatch.exists || item.children(matching: .menu).count > 0 {
                    item.hover()
                    app.typeKey(.escape, modifierFlags: [])
                    app.typeKey(.escape, modifierFlags: [])
                    continue
                }
                item.click()
                tried += 1
                Thread.sleep(forTimeInterval: 1)
                if let message = visibleError() {
                    problems.append("\(menuName) → \(title): \(message)")
                }
                dismissAnything()
                if !window.exists || !editor.exists {
                    problems.append("\(menuName) → \(title) left no editor window")
                    launch()
                }
            }
        }
        XCTAssertGreaterThan(tried, 20, "Too few menu items were tried")
        problems.forEach { print("Menu item failed: \($0)") }
        XCTAssertTrue(problems.isEmpty, "Menu items that failed: " + problems.joined(separator: "; "))
    }

    /// Closes sheets, panels, popovers and extra windows a command opened.
    private func dismissAnything() {
        for _ in 0..<3 {
            if app.sheets.count == 0 && app.dialogs.count == 0 && app.popovers.count == 0 { break }
            app.typeKey(.escape, modifierFlags: [])
            Thread.sleep(forTimeInterval: 0.5)
        }
        for _ in 0..<2 where app.sheets.count > 0 {
            app.sheets.firstMatch.buttons["Cancel"].firstMatch.clickIfExists()
        }
        // Close any extra windows, such as a new document, without saving.
        while app.windows.count > 1 {
            app.typeKey("w", modifierFlags: .command)
            Thread.sleep(forTimeInterval: 0.5)
            if let dontSave = app.sheets.buttons.matching(NSPredicate(format: "title BEGINSWITH 'Delete' OR title BEGINSWITH 'Don'")).allElementsBoundByIndex.first {
                dontSave.click()
            }
            if app.windows.count > 1, app.sheets.count == 0, app.dialogs.count == 0 { continue }
            break
        }
        if app.windows.count > 0, !editor.exists { app.windows.firstMatch.click() }
    }

    // MARK: File

    func testNewOpensAnEmptyWindow() throws {
        launch()
        let before = app.windows.count
        choose("File", "New")
        XCTAssertTrue(app.windows.element(boundBy: before).waitForExistence(timeout: 10), "File → New opened no window")
        assertNoError("File → New")
    }

    func testOpenShowsThePanel() throws {
        launch()
        choose("File", "Open…")
        let panel = app.dialogs.firstMatch.exists ? app.dialogs.firstMatch : app.windows["Open"]
        XCTAssertTrue(panel.waitForExistence(timeout: 10) || app.sheets.firstMatch.exists, "File → Open… showed no panel")
        assertNoError("File → Open…")
        app.typeKey(.escape, modifierFlags: [])
    }

    func testSaveWritesTheFile() throws {
        launch()
        replaceText(with: "Saved by the menu test.")
        choose("File", "Save")
        let deadline = Date().addingTimeInterval(10)
        var saved = ""
        while Date() < deadline {
            saved = (try? String(contentsOf: file, encoding: .utf8)) ?? ""
            if saved == "Saved by the menu test." { break }
            Thread.sleep(forTimeInterval: 0.25)
        }
        XCTAssertEqual(saved, "Saved by the menu test.", "File → Save didn't write the file")
        assertNoError("File → Save")
    }

    func testDuplicateOpensACopy() throws {
        launch()
        let before = app.windows.count
        choose("File", "Duplicate")
        XCTAssertTrue(app.windows.element(boundBy: before).waitForExistence(timeout: 10), "File → Duplicate opened no window")
        assertNoError("File → Duplicate")
    }

    func testRenameStartsEditingTheTitle() throws {
        launch()
        choose("File", "Rename…")
        Thread.sleep(forTimeInterval: 1)
        assertNoError("File → Rename…")
        app.typeKey(.escape, modifierFlags: [])
    }

    // MARK: Edit

    func testUndoRedoCutCopyPaste() throws {
        launch()
        replaceText(with: "one")
        editor.typeText(" two")
        choose("Edit", "undo:")
        XCTAssertFalse(editorText.hasSuffix("two"), "Edit → Undo didn't undo typing")
        choose("Edit", "redo:")
        XCTAssertTrue(editorText.hasSuffix("two"), "Edit → Redo didn't redo typing")

        replaceText(with: "copy me")
        editor.typeKey("a", modifierFlags: .command)
        choose("Edit", "Cut")
        XCTAssertEqual(editorText, "", "Edit → Cut didn't remove the text")
        choose("Edit", "Paste")
        // macOS may capitalize the first word as it's typed.
        XCTAssertEqual(editorText.lowercased(), "copy me", "Edit → Paste didn't paste")
        editor.typeKey("a", modifierFlags: .command)
        choose("Edit", "Copy")
        editor.typeKey(.rightArrow, modifierFlags: [])
        choose("Edit", "Paste")
        XCTAssertEqual(editorText.lowercased(), "copy mecopy me", "Edit → Copy didn't copy")
        choose("Edit", "Select All")
        editor.typeText("x")
        XCTAssertEqual(editorText, "x", "Edit → Select All didn't select everything")
    }

    func testFindShowsTheFindBar() throws {
        launch()
        choose("Edit", "Find", "Find…")
        XCTAssertTrue(window.searchFields.firstMatch.waitForExistence(timeout: 5), "Edit → Find → Find… showed no find bar")
        assertNoError("Edit → Find")
    }

    func testSpellingTogglesTurnOnAndOff() throws {
        launch()
        for title in ["Check Spelling While Typing", "Check Grammar With Spelling"] {
            choose("Edit", "Spelling and Grammar", title)
            choose("Edit", "Spelling and Grammar", title)
            assertNoError("Edit → Spelling and Grammar → \(title)")
        }
    }

    // MARK: Format

    func testEveryFormatCommand() throws {
        launch()
        let cases: [(path: [String], input: String, expected: String)] = [
            (["Bold"], "word", "**word**"),
            (["Italic"], "word", "*word*"),
            (["Strikethrough"], "word", "~~word~~"),
            (["Inline Code"], "word", "`word`"),
            (["Link"], "word", "[word](https://)"),
            (["Heading", "Heading 1"], "Title", "# Title"),
            (["Heading", "Heading 2"], "Title", "## Title"),
            (["Heading", "Heading 3"], "Title", "### Title"),
            (["Heading", "Heading 4"], "Title", "#### Title"),
            (["Heading", "Heading 5"], "Title", "##### Title"),
            (["Heading", "Heading 6"], "Title", "###### Title"),
            (["Block Quote"], "quote", "> quote"),
            (["Code Block"], "code", "```\ncode\n```"),
            (["Bulleted List"], "item", "- item"),
            (["Numbered List"], "item", "1. item"),
        ]
        for test in cases {
            replaceText(with: test.input)
            editor.typeKey("a", modifierFlags: .command)
            let path = ["Format"] + test.path
            switch path.count {
            case 2: choose(path[0], path[1])
            default: choose(path[0], path[1], path[2])
            }
            let name = path.joined(separator: " → ")
            XCTAssertTrue(editorText.hasPrefix(test.expected), "\(name) gave \(editorText.debugDescription), expected \(test.expected.debugDescription)")
            editor.typeKey("z", modifierFlags: .command)
            XCTAssertEqual(editorText, test.input, "Undo after \(name) didn't restore the text")
        }
    }

    func testInsertTableSheet() throws {
        launch()
        replaceText(with: "Intro")
        choose("Format", "Insert Table…")
        let sheet = window.sheets.firstMatch
        XCTAssertTrue(sheet.waitForExistence(timeout: 5), "Format → Insert Table… showed no sheet")
        sheet.buttons["Insert"].click()
        XCTAssertTrue(editorText.contains("| Column 1 |"), "Insert Table… didn't insert a table")
        assertNoError("Format → Insert Table…")
    }

    // MARK: View

    func testShowPreviewTurnsOnAndOff() throws {
        launch()
        choose("View", "Show Preview")
        XCTAssertTrue(window.webViews.firstMatch.waitForExistence(timeout: 10), "View → Show Preview showed no preview")
        for layout in ["Side by Side", "Preview Only", "Separate Window"] where menuHas("View", "Preview Layout", layout) {
            choose("View", "Preview Layout", layout)
            Thread.sleep(forTimeInterval: 1)
            XCTAssertTrue(app.webViews.firstMatch.waitForExistence(timeout: 5), "Preview Layout → \(layout) lost the preview")
            if layout == "Preview Only" { app.windows.firstMatch.click() }
            assertNoError("View → Preview Layout → \(layout)")
        }
        choose("View", "Preview Layout", "Side by Side")
        choose("View", "Show Preview")
        let gone = NSPredicate(format: "exists == false")
        expectation(for: gone, evaluatedWith: app.webViews.firstMatch)
        waitForExpectations(timeout: 5)
        XCTAssertTrue(editor.exists, "Turning the preview off lost the editor")
    }

    private func menuHas(_ path: String...) -> Bool {
        var container = menu(path[0])
        container.click()
        for title in path.dropFirst().dropLast() {
            let item = container.menuItems[title].firstMatch
            guard item.waitForExistence(timeout: 2) else { app.typeKey(.escape, modifierFlags: []); return false }
            item.hover()
            container = item
        }
        let found = container.menuItems[path.last!].firstMatch.waitForExistence(timeout: 2)
        app.typeKey(.escape, modifierFlags: [])
        app.typeKey(.escape, modifierFlags: [])
        return found
    }

    func testEveryTheme() throws {
        launch()
        for theme in ["Light", "Sepia", "Dark", "System"] where menuHas("View", "Theme", theme) {
            choose("View", "Theme", theme)
            Thread.sleep(forTimeInterval: 0.5)
            XCTAssertTrue(editor.exists, "Theme → \(theme) lost the editor")
            assertNoError("View → Theme → \(theme)")
        }
    }

    func testStatusBarTurnsOnAndOff() throws {
        launch()
        let stat = window.buttons["statusStat"]
        XCTAssertTrue(stat.waitForExistence(timeout: 5), "The status bar isn't showing")
        choose("View", "Show Status Bar")
        XCTAssertFalse(stat.waitForExistence(timeout: 2), "View → Show Status Bar didn't hide it")
        choose("View", "Show Status Bar")
        XCTAssertTrue(stat.waitForExistence(timeout: 5), "View → Show Status Bar didn't bring it back")
        stat.click()
        XCTAssertTrue(app.popovers.firstMatch.waitForExistence(timeout: 5), "The statistics popover didn't open")
        app.typeKey(.escape, modifierFlags: [])
    }

    func testFocusModeTurnsOnAndOffCleanly() throws {
        launch()
        let normal = TextPixels.dark(in: editor.screenshot())
        for unit in ["Sentence", "Paragraph"] {
            choose("View", "Focus On", unit)
            choose("View", "Focus Mode")
            Thread.sleep(forTimeInterval: 1)
            let focused = TextPixels.dark(in: editor.screenshot())
            XCTAssertLessThan(focused, normal / 2, "Focus Mode (\(unit)) didn't dim the other text (\(normal) → \(focused) dark pixels)")
            choose("View", "Focus Mode")
            Thread.sleep(forTimeInterval: 1)
            let restored = TextPixels.dark(in: editor.screenshot())
            XCTAssertGreaterThan(restored, normal * 8 / 10, "Turning Focus Mode (\(unit)) off left text dimmed (\(normal) → \(restored) dark pixels)")
        }
    }

    func testTypewriterScrollingTurnsOnAndOffCleanly() throws {
        launch()
        editor.typeKey(.upArrow, modifierFlags: .command)
        let before = TextPixels.darkRows(in: editor.screenshot())
        choose("View", "Typewriter Scrolling")
        var on = TextPixels.darkRows(in: editor.screenshot())
        let deadline = Date().addingTimeInterval(5)
        while on.firstDarkFraction <= 0.35 && Date() < deadline {
            Thread.sleep(forTimeInterval: 0.5)
            on = TextPixels.darkRows(in: editor.screenshot())
        }
        XCTAssertGreaterThan(on.firstDarkFraction, 0.35,
                             "With Typewriter Scrolling on, the first line should move down to the middle (top text at \(on.firstDarkFraction), before \(before.firstDarkFraction)). On screen: \(ScreenWindows.describe(at: editor.frame))")
        choose("View", "Typewriter Scrolling")
        Thread.sleep(forTimeInterval: 1)
        let off = TextPixels.darkRows(in: editor.screenshot())
        XCTAssertLessThan(abs(off.firstDarkFraction - before.firstDarkFraction), 0.05,
                          "Turning Typewriter Scrolling off didn't put the text back without a click (\(before.firstDarkFraction) → \(off.firstDarkFraction))")
    }

    func testFullScreenEntersAndExits() throws {
        launch()
        let small = window.frame
        choose("View", "toggleFullScreen:")
        Thread.sleep(forTimeInterval: 3)
        XCTAssertGreaterThan(window.frame.width, small.width, "Full screen didn't enlarge the window")
        assertNoError("Enter Full Screen")
        // The menu bar stays hidden in full screen on the test Mac, so this
        // leaves full screen with the item's own shortcuts.
        app.typeKey("f", modifierFlags: [.control, .command])
        Thread.sleep(forTimeInterval: 3)
        if window.frame.width > small.width + 2 {
            app.typeKey("f", modifierFlags: .function)
            Thread.sleep(forTimeInterval: 3)
        }
        XCTAssertEqual(window.frame.width, small.width, accuracy: 2, "Leaving full screen didn't restore the window")
    }

    // MARK: Help

    func testHelpShowsTheCheatSheet() throws {
        launch()
        choose("Help", "Markdown Cheat Sheet")
        let sheet = app.windows["Markdown Cheat Sheet"]
        XCTAssertTrue(sheet.waitForExistence(timeout: 5), "Help → Markdown Cheat Sheet opened no window")
        let bold = sheet.descendants(matching: .any)
            .matching(NSPredicate(format: "label CONTAINS[c] %@ OR title CONTAINS[c] %@", "bold", "bold")).firstMatch
        XCTAssertTrue(bold.waitForExistence(timeout: 5), "The cheat sheet doesn't list bold: \(sheet.debugDescription)")
        assertNoError("Help → Markdown Cheat Sheet")
    }

    // MARK: Draft Mode

    func testDraftModeOnlyAddsText() throws {
        launch()
        replaceText(with: "one two")
        choose("View", "Draft Mode")
        XCTAssertTrue(window.staticTexts["draftModeLabel"].waitForExistence(timeout: 5),
                      "The status bar doesn't say Draft Mode")

        editor.typeText(" three")
        XCTAssertEqual(editorText, "one two three", "Draft Mode should still let you type")
        editor.typeKey(.delete, modifierFlags: [])
        XCTAssertEqual(editorText, "one two three", "Delete removed text in Draft Mode")
        editor.typeKey(.delete, modifierFlags: .option)
        XCTAssertEqual(editorText, "one two three", "Option-Delete removed a word in Draft Mode")
        editor.typeKey("z", modifierFlags: .command)
        XCTAssertEqual(editorText, "one two three", "Undo removed typing in Draft Mode")
        editor.typeKey("a", modifierFlags: .command)
        editor.typeKey("x", modifierFlags: .command)
        XCTAssertEqual(editorText, "one two three", "Cut removed text in Draft Mode")
        editor.typeText("x")
        XCTAssertEqual(editorText, "one two three", "Typing over a selection replaced it in Draft Mode")
        // Wrapping a selection in marks only adds characters, so it still works.
        choose("Format", "Bold")
        XCTAssertEqual(editorText, "**one two three**", "Format → Bold should still wrap the selection in Draft Mode")

        menu("Edit").click()
        let undo = menu("Edit").menus.firstMatch.menuItems.matching(identifier: "undo:").firstMatch
        XCTAssertTrue(undo.waitForExistence(timeout: 5), "No Edit → Undo item")
        XCTAssertFalse(undo.isEnabled, "Edit → Undo should be off in Draft Mode")
        app.typeKey(.escape, modifierFlags: [])

        choose("View", "Draft Mode")
        XCTAssertFalse(window.staticTexts["draftModeLabel"].waitForExistence(timeout: 2),
                       "The status bar still says Draft Mode after it's off")
        XCTAssertEqual(editorText, "**one two three**", "Turning Draft Mode off changed the text")
        editor.typeKey(.rightArrow, modifierFlags: .command)
        editor.typeKey(.delete, modifierFlags: [])
        XCTAssertEqual(editorText, "**one two three*", "Delete should work again once Draft Mode is off")
        choose("Edit", "undo:")
        XCTAssertEqual(editorText, "**one two three**", "Undo should work again once Draft Mode is off")
    }

    // MARK: Settings and About

    private func openSettings() -> XCUIElement {
        app.typeKey(",", modifierFlags: .command)
        let settings = app.windows.matching(NSPredicate(format: "identifier CONTAINS[c] 'settings' OR title IN %@",
                                                        ["Editor", "Appearance", "Writing", "Preview"])).firstMatch
        XCTAssertTrue(settings.waitForExistence(timeout: 5), "Genko → Settings… opened no window. Windows: \(app.windows.allElementsBoundByIndex.map(\.title))")
        return settings
    }

    private func settingsTab(_ settings: XCUIElement, _ name: String) {
        let tab = settings.toolbars.buttons[name].firstMatch
        XCTAssertTrue(tab.waitForExistence(timeout: 5), "Settings has no \(name) tab: \(settings.toolbars.buttons.allElementsBoundByIndex.map(\.label))")
        tab.click()
    }

    func testSettingsFontSizeChangesTheEditor() throws {
        launch()
        // Once Settings is open, it's the first window, so find the editor by its name.
        let editor = app.textViews["Document text"].firstMatch
        let before = TextPixels.dark(in: editor.screenshot())
        let settings = openSettings()
        settingsTab(settings, "Editor")
        // The Editor tab's only stepper is the font size.
        let stepper = settings.steppers.firstMatch
        XCTAssertTrue(stepper.waitForExistence(timeout: 5), "Settings → Editor has no font size: \(settings.debugDescription)")
        for _ in 0..<8 { stepper.incrementArrows.firstMatch.click() }
        XCTAssertTrue(settings.staticTexts["24 pt"].waitForExistence(timeout: 3), "The font size didn't go up to 24 pt")
        Thread.sleep(forTimeInterval: 1)
        let after = TextPixels.dark(in: editor.screenshot())
        XCTAssertGreaterThan(Double(after), Double(before) * 1.2,
                             "24 pt text should cover more of the editor than 16 pt (\(before) → \(after) dark pixels)")

        let font = settings.popUpButtons.firstMatch
        XCTAssertTrue(font.exists, "Settings → Editor has no font menu")
        for name in ["New York", "SF Mono", "System (San Francisco)"] {
            font.click()
            settings.menuItems[name].firstMatch.click()
            Thread.sleep(forTimeInterval: 0.5)
            XCTAssertTrue(editor.exists, "Choosing \(name) lost the editor")
        }
        let lineWidth = settings.sliders.firstMatch
        XCTAssertTrue(lineWidth.exists, "Settings → Editor has no line width")
        lineWidth.adjust(toNormalizedSliderPosition: 0)
        XCTAssertTrue(settings.staticTexts["About 50 characters a line"].waitForExistence(timeout: 3),
                      "The narrowest line width should be 50 characters")
        Thread.sleep(forTimeInterval: 0.5)
        XCTAssertTrue(editor.exists, "Changing the line width lost the editor")
    }

    func testEverySettingsTabHasItsControls() throws {
        launch()
        let settings = openSettings()
        settingsTab(settings, "Appearance")
        for theme in ["theme-light", "theme-sepia", "theme-dark", "theme-system"] {
            let swatch = settings.buttons[theme].firstMatch
            XCTAssertTrue(swatch.waitForExistence(timeout: 3), "Settings → Appearance has no \(theme) swatch")
            swatch.click()
        }
        XCTAssertTrue(settings.checkBoxes["settingsStatusBar"].firstMatch.exists, "No status bar setting")

        settingsTab(settings, "Writing")
        for id in ["settingsSpelling", "settingsGrammar", "settingsTypewriter"] {
            XCTAssertTrue(settings.checkBoxes[id].firstMatch.waitForExistence(timeout: 3), "Settings → Writing has no \(id)")
        }
        let strongly = settings.radioButtons["Strongly"].firstMatch
        XCTAssertTrue(strongly.exists, "Settings → Writing has no Dim the rest: \(settings.debugDescription)")
        strongly.click()
        let spelling = settings.checkBoxes["settingsSpelling"].firstMatch
        spelling.click()
        // The Edit menu shows the editor's spelling setting once its window is in front.
        app.textViews["Document text"].firstMatch.click()
        menu("Edit").click()
        menu("Edit").menus.firstMatch.menuItems["Spelling and Grammar"].hover()
        let check = app.menuItems["Check Spelling While Typing"].firstMatch
        XCTAssertTrue(check.waitForExistence(timeout: 5), "No Check Spelling While Typing item")
        // A menu item's value says whether it's ticked, where XCUITest can read it.
        let ticked = (check.value as? Int).map { $0 != 0 } ?? (check.value as? Bool)
        app.typeKey(.escape, modifierFlags: [])
        app.typeKey(.escape, modifierFlags: [])
        if let ticked {
            XCTAssertFalse(ticked, "Turning spelling off in Settings didn't turn it off in the editor")
        } else {
            print("warning: couldn't read whether Check Spelling While Typing is ticked")
        }

        // The editor's window came to the front for the Edit menu, so bring Settings back.
        _ = openSettings()
        settingsTab(settings, "Preview")
        XCTAssertTrue(settings.checkBoxes["settingsShowPreview"].firstMatch.waitForExistence(timeout: 3),
                      "No preview setting: \(settings.debugDescription)")
        XCTAssertTrue(settings.popUpButtons["settingsPreviewLayout"].firstMatch.exists, "No preview layout setting")
        assertNoError("Settings")
    }

    func testAboutShowsTheVersionAndAcknowledgments() throws {
        launch()
        choose("Genko", "About Genko")
        let about = app.windows["About Genko"]
        XCTAssertTrue(about.waitForExistence(timeout: 5), "Genko → About Genko opened no window")
        XCTAssertTrue(about.staticTexts["原稿"].exists || about.staticTexts["Genkō"].exists, "About doesn't show 原稿")
        let version = about.staticTexts["aboutVersion"]
        XCTAssertTrue(version.exists, "About doesn't show the version")
        let versionText = (version.value as? String) ?? version.label
        XCTAssertTrue(versionText.hasPrefix("Version 0.1.0"), "About shows \(versionText)")
        XCTAssertTrue(about.staticTexts["Free software under the MIT License."].exists, "About doesn't name the license")
        about.buttons["aboutAcknowledgments"].click()
        let acknowledgments = app.windows["Acknowledgments"]
        XCTAssertTrue(acknowledgments.waitForExistence(timeout: 5), "Acknowledgments… opened no window")
        let text = acknowledgments.textViews.firstMatch.value as? String ?? ""
        for name in ["swift-markdown", "cmark-gfm", "KaTeX", "SIL Open Font License"] {
            XCTAssertTrue(text.contains(name), "The acknowledgments don't mention \(name)")
        }
    }

    func testToolbarHidesAndShows() throws {
        launch()
        let bold = window.toolbars.buttons.firstMatch
        XCTAssertTrue(bold.waitForExistence(timeout: 5), "The format toolbar isn't showing")
        choose("View", "toggleToolbarShown:|Hide Toolbar|Show Toolbar")
        XCTAssertFalse(bold.waitForExistence(timeout: 2), "View → Hide Toolbar didn't hide it")
        choose("View", "toggleToolbarShown:|Hide Toolbar|Show Toolbar")
        XCTAssertTrue(bold.waitForExistence(timeout: 5), "View → Show Toolbar didn't bring it back")
        choose("View", "runToolbarCustomizationPalette:")
        XCTAssertTrue(window.sheets.firstMatch.waitForExistence(timeout: 5), "Customize Toolbar… showed no sheet")
        window.sheets.firstMatch.buttons["Done"].clickIfExists()
    }
}

/// Lists other apps' windows that overlap a spot, to explain a click that can't land.
enum ScreenWindows {
    static func describe(at frame: CGRect) -> String {
        guard let list = CGWindowListCopyWindowInfo([.optionOnScreenOnly, .excludeDesktopElements], kCGNullWindowID) as? [[String: Any]] else {
            return "window list unavailable"
        }
        let rows = list.compactMap { info -> String? in
            guard let boundsInfo = info[kCGWindowBounds as String] as? NSDictionary,
                  let bounds = CGRect(dictionaryRepresentation: boundsInfo),
                  bounds.intersects(frame) else { return nil }
            let owner = info[kCGWindowOwnerName as String] as? String ?? "?"
            let layer = info[kCGWindowLayer as String] as? Int ?? 0
            let name = info[kCGWindowName as String] as? String ?? ""
            return "\(owner) layer \(layer) \(name) \(bounds.integral)"
        }
        let alert = SystemAlert.text().map { " | system alert says: \($0)" } ?? ""
        return (rows.isEmpty ? "nothing" : rows.joined(separator: " | ")) + alert
    }
}

/// A system alert, such as a permission request, shown by UserNotificationCenter.
enum SystemAlert {
    /// The process that owns an on-screen UserNotificationCenter window, if any.
    static var ownerPID: pid_t? {
        guard let list = CGWindowListCopyWindowInfo([.optionOnScreenOnly, .excludeDesktopElements], kCGNullWindowID) as? [[String: Any]] else {
            return nil
        }
        for info in list where (info[kCGWindowOwnerName as String] as? String) == "UserNotificationCenter" {
            if let pid = info[kCGWindowOwnerPID as String] as? Int { return pid_t(pid) }
        }
        return nil
    }

    private static var reported = false

    /// Fails `test` the first time an alert is found on screen, with what it says,
    /// so the log shows which test left it there.
    static func reportFirstSighting(_ when: String, _ test: String) {
        guard !reported, let text = text() else { return }
        reported = true
        XCTFail("A system alert was on screen \(when) \(test): \(text)")
    }

    /// The alert's text and buttons, or nil when none is showing.
    static func text() -> String? {
        guard let pid = ownerPID else { return nil }
        var parts: [String] = windowNames(of: pid)
        collect(AXUIElementCreateApplication(pid), into: &parts, depth: 0)
        if parts.isEmpty {
            return "(an alert is showing, but its text can't be read; accessibility trusted: \(AXIsProcessTrusted()))"
        }
        return parts.joined(separator: " ")
    }

    /// Waits up to `timeout` for an alert, then closes it by quitting
    /// UserNotificationCenter. Returns what the alert said, or nil if none came.
    static func dismiss(waitingUpTo timeout: TimeInterval) -> String? {
        let deadline = Date().addingTimeInterval(timeout)
        while ownerPID == nil, Date() < deadline { Thread.sleep(forTimeInterval: 0.25) }
        guard let pid = ownerPID else { return nil }
        let description = text() ?? ""
        kill(pid, SIGTERM)
        let gone = Date().addingTimeInterval(5)
        while ownerPID != nil, Date() < gone { Thread.sleep(forTimeInterval: 0.25) }
        return description
    }

    private static func windowNames(of pid: pid_t) -> [String] {
        let list = CGWindowListCopyWindowInfo([.optionOnScreenOnly], kCGNullWindowID) as? [[String: Any]] ?? []
        return list.filter { ($0[kCGWindowOwnerPID as String] as? Int) == Int(pid) }
            .compactMap { $0[kCGWindowName as String] as? String }
            .filter { !$0.isEmpty }
    }

    private static func collect(_ element: AXUIElement, into parts: inout [String], depth: Int) {
        guard depth < 8, parts.count < 20 else { return }
        let role = attribute(element, kAXRoleAttribute) ?? ""
        let words = [attribute(element, kAXValueAttribute), attribute(element, kAXTitleAttribute), attribute(element, kAXDescriptionAttribute)]
            .compactMap { $0 }.filter { !$0.isEmpty }
        if let first = words.first, role == kAXStaticTextRole || role == kAXButtonRole || role == kAXWindowRole {
            parts.append(role == kAXButtonRole ? "[\(first)]" : first)
        }
        var children: CFTypeRef?
        guard AXUIElementCopyAttributeValue(element, kAXChildrenAttribute as CFString, &children) == .success,
              let list = children as? [AXUIElement] else { return }
        for child in list { collect(child, into: &parts, depth: depth + 1) }
    }

    private static func attribute(_ element: AXUIElement, _ name: String) -> String? {
        var value: CFTypeRef?
        guard AXUIElementCopyAttributeValue(element, name as CFString, &value) == .success else { return nil }
        return value as? String
    }
}

/// Measures dark text in a screenshot of the light theme.
enum TextPixels {
    struct Rows {
        /// How far down the image the first row with dark text is, from 0 to 1.
        let firstDarkFraction: Double
    }

    static func dark(in screenshot: XCUIScreenshot) -> Int {
        var count = 0
        scan(screenshot) { _, _, dark in if dark { count += 1 } }
        return count
    }

    static func darkRows(in screenshot: XCUIScreenshot) -> Rows {
        var first: Int?
        var height = 1
        scan(screenshot) { y, h, dark in
            height = h
            if dark, first == nil || y < first! { first = y }
        }
        return Rows(firstDarkFraction: Double(first ?? height) / Double(height))
    }

    private static func scan(_ screenshot: XCUIScreenshot, _ visit: (Int, Int, Bool) -> Void) {
        guard let cgImage = screenshot.image.cgImage(forProposedRect: nil, context: nil, hints: nil) else { return }
        let rep = NSBitmapImageRep(cgImage: cgImage)
        for y in stride(from: 0, to: rep.pixelsHigh, by: 2) {
            for x in stride(from: 0, to: rep.pixelsWide, by: 2) {
                guard let color = rep.colorAt(x: x, y: y)?.usingColorSpace(.sRGB) else { continue }
                let luminance = 0.2126 * color.redComponent + 0.7152 * color.greenComponent + 0.0722 * color.blueComponent
                visit(y, rep.pixelsHigh, luminance < 0.35)
            }
        }
    }
}

extension XCUIElement {
    func clickIfExists() {
        if exists { click() }
    }
}
