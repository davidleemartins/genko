import XCTest
import AppKit
@testable import Genko

final class EditorTests: XCTestCase {
    private var controller: EditorController!
    private var textView: GenkoTextView!
    private var scrollView: NSScrollView!
    private var window: NSWindow!

    override func setUp() {
        super.setUp()
        Preferences.registerDefaults()
        (scrollView, textView) = GenkoTextView.makeScrollable()
        window = NSWindow(contentRect: NSRect(x: 0, y: 0, width: 900, height: 700), styleMask: [.titled, .resizable], backing: .buffered, defer: true)
        window.contentView = scrollView
        controller = EditorController()
        controller.attach(textView)
    }

    override func tearDown() {
        window = nil
        controller = nil
        textView = nil
        scrollView = nil
        super.tearDown()
    }

    private func font(at location: Int) -> NSFont? {
        textView.textStorage?.attribute(.font, at: location, effectiveRange: nil) as? NSFont
    }

    private func isItalic(_ font: NSFont?) -> Bool {
        font?.fontDescriptor.symbolicTraits.contains(.italic) ?? false
    }

    func testMathResultsAreOff() throws {
        guard #available(macOS 15.0, *) else { throw XCTSkip("Math Results needs macOS 15") }
        XCTAssertEqual(textView.mathExpressionCompletionType, .no)
    }

    func testUsesTextKit2() {
        XCTAssertNotNil(textView.textLayoutManager)
    }

    func testHeadingsAreLargerThanBodyText() throws {
        controller.load(MarkdownDocument(text: "# Title\n\nBody text.\n"))
        let heading = try XCTUnwrap(font(at: 3))
        let body = try XCTUnwrap(font(at: 10))
        XCTAssertGreaterThan(heading.pointSize, body.pointSize)
    }

    func testSyntaxMarksAreDimmed() throws {
        controller.load(MarkdownDocument(text: "Some **bold** words.\n"))
        let storage = try XCTUnwrap(textView.textStorage)
        let markColor = storage.attribute(.foregroundColor, at: 5, effectiveRange: nil) as? NSColor
        let textColor = storage.attribute(.foregroundColor, at: 8, effectiveRange: nil) as? NSColor
        XCTAssertEqual(markColor, controller.palette.dimmed)
        XCTAssertEqual(textColor, controller.palette.text)
    }

    func testTypingRestylesTheEditedParagraph() {
        let document = MarkdownDocument(text: "First paragraph.\n\nSecond paragraph.\n")
        controller.load(document)
        textView.setSelectedRange(NSRange(location: 18, length: 0))
        textView.insertText("*", replacementRange: textView.selectedRange())
        textView.setSelectedRange(NSRange(location: 25, length: 0))
        textView.insertText("*", replacementRange: textView.selectedRange())
        XCTAssertEqual(document.text, "First paragraph.\n\n*Second* paragraph.\n")

        controller.flushRestyle()
        XCTAssertTrue(isItalic(font(at: 20)))
        XCTAssertFalse(isItalic(font(at: 3)))
    }

    func testTextTypedAfterBoldIsPlainBeforeRestyle() throws {
        controller.load(MarkdownDocument(text: "Some **bold**\n"))
        textView.setSelectedRange(NSRange(location: 13, length: 0))
        textView.insertText(" more", replacementRange: textView.selectedRange())
        // Before the pause in typing, the new words already look plain.
        let typed = try XCTUnwrap(font(at: 15))
        XCTAssertFalse(typed.fontDescriptor.symbolicTraits.contains(.bold))
        let color = textView.textStorage?.attribute(.foregroundColor, at: 15, effectiveRange: nil) as? NSColor
        XCTAssertEqual(color, controller.palette.text)
    }

    func testTextTypedAfterHeadingLineIsBodySize() throws {
        controller.load(MarkdownDocument(text: "# Title"))
        textView.setSelectedRange(NSRange(location: 7, length: 0))
        textView.insertText("\nNext", replacementRange: textView.selectedRange())
        let typed = try XCTUnwrap(font(at: 9))
        XCTAssertEqual(typed.pointSize, controller.palette.bodyFont.pointSize, accuracy: 0.1)
    }

    func testFormatBoldWrapsTheSelectionAndUndoes() throws {
        let undoManager = UndoManager()
        undoManager.groupsByEvent = false
        controller.undoManager = undoManager
        controller.load(MarkdownDocument(text: "make this bold\n"))
        textView.setSelectedRange(NSRange(location: 10, length: 4))
        undoManager.beginUndoGrouping()
        textView.formatBold(nil)
        undoManager.endUndoGrouping()
        XCTAssertEqual(textView.string, "make this **bold**\n")
        XCTAssertEqual(textView.selectedRange(), NSRange(location: 12, length: 4))

        XCTAssertTrue(undoManager.canUndo)
        undoManager.undo()
        XCTAssertEqual(textView.string, "make this bold\n")
    }

    func testHeadingCommandTogglesTheLine() {
        controller.load(MarkdownDocument(text: "Title\n"))
        textView.setSelectedRange(NSRange(location: 2, length: 0))
        textView.formatHeading2(nil)
        XCTAssertEqual(textView.string, "## Title\n")
        textView.formatHeading2(nil)
        XCTAssertEqual(textView.string, "Title\n")
    }

    func testWritingColumnIsCentered() {
        // The text view tracks its scroll view's width, so size the window.
        window.setContentSize(NSSize(width: 1400, height: 700))
        scrollView.layoutSubtreeIfNeeded()
        let width = textView.bounds.width
        XCTAssertGreaterThan(width, 1300)
        let inset = textView.textContainerInset.width
        XCTAssertGreaterThan(inset, 200)
        let column = width - 2 * inset
        let characters = column / controller.palette.averageCharacterWidth
        XCTAssertEqual(characters, 72, accuracy: 2)
    }

    func testSepiaPaletteRestylesText() {
        controller.load(MarkdownDocument(text: "Plain words.\n"))
        controller.setPalette(.sepia)
        let color = textView.textStorage?.attribute(.foregroundColor, at: 0, effectiveRange: nil) as? NSColor
        XCTAssertEqual(color, EditorPalette.sepia.text)
        XCTAssertEqual(textView.backgroundColor, EditorPalette.sepia.background)
    }

    // MARK: The 50,000-word document

    private func longFixture() throws -> String {
        let root = URL(fileURLWithPath: #filePath)
            .deletingLastPathComponent()
            .deletingLastPathComponent()
            .deletingLastPathComponent()
        let url = root.appendingPathComponent("TestFixtures/long.md")
        return try String(contentsOf: url, encoding: .utf8)
    }

    /// Typing in the middle of the long document restyles only nearby blocks, so
    /// each pause costs a few milliseconds, not a whole-document parse.
    func testTypingInLongDocumentStaysFast() throws {
        let text = try longFixture()
        controller.load(MarkdownDocument(text: text))
        controller.restyleAllNow()
        let middle = (textView.string as NSString).length / 2

        let keystrokes = 200
        let start = Date()
        for index in 0..<keystrokes {
            textView.setSelectedRange(NSRange(location: middle + index, length: 0))
            textView.insertText("a", replacementRange: textView.selectedRange())
            controller.flushRestyle()
        }
        let perKeystroke = Date().timeIntervalSince(start) / Double(keystrokes)
        print("Long document: \(String(format: "%.2f", perKeystroke * 1000)) ms per keystroke with restyle")
        // A frame is about 16 ms. This is a loose bound for a shared CI machine.
        XCTAssertLessThan(perKeystroke, 0.05)
    }

    func testLongDocumentFullStyle() throws {
        let text = try longFixture()
        controller.load(MarkdownDocument(text: text))
        measure {
            controller.restyleAllNow()
        }
    }

    // MARK: M3 writing features

    func testFocusModeFollowsTheInsertionPoint() {
        let text = "First sentence. Second one.\n\nNext paragraph here.\n"
        controller.load(MarkdownDocument(text: text))
        controller.setFocus(.sentence)
        textView.setSelectedRange(NSRange(location: 20, length: 0))
        XCTAssertEqual(controller.focusedRange.map { (text as NSString).substring(with: $0) }, "Second one.")

        controller.setFocus(.paragraph)
        textView.setSelectedRange(NSRange(location: 32, length: 0))
        XCTAssertEqual(controller.focusedRange.map { (text as NSString).substring(with: $0) }, "Next paragraph here.\n")

        controller.setFocus(nil)
        XCTAssertNil(controller.focusedRange)
    }

    func testInsertTableIsOneUndoableEdit() {
        let undo = UndoManager()
        undo.groupsByEvent = false
        controller.undoManager = undo
        controller.load(MarkdownDocument(text: "Intro"))
        textView.setSelectedRange(NSRange(location: 5, length: 0))
        undo.beginUndoGrouping()
        textView.insertTable(rows: 1, columns: 2)
        undo.endUndoGrouping()
        XCTAssertEqual(textView.string, "Intro\n\n| Column 1 | Column 2 |\n| --- | --- |\n|   |   |\n")
        XCTAssertEqual((textView.string as NSString).substring(with: textView.selectedRange()), "Column 1")
        XCTAssertTrue(undo.canUndo)
        undo.undo()
        XCTAssertEqual(textView.string, "Intro")
    }

    func testTypewriterScrollingCentersTheInsertionPoint() throws {
        let lines = (1...300).map { "Line \($0) of a long document." }
        controller.load(MarkdownDocument(text: lines.joined(separator: "\n\n")))
        controller.restyleAllNow()
        textView.typewriterScrolling = true
        let middle = (textView.string as NSString).range(of: "Line 150 ").location
        textView.setSelectedRange(NSRange(location: middle, length: 0))
        textView.centerInsertionPoint()
        let caret = try XCTUnwrap(textView.insertionPointMidY())
        let visible = textView.visibleRect
        XCTAssertLessThan(abs(caret - visible.midY), visible.height * 0.2,
                          "The insertion point should be near the middle of the editor")
        XCTAssertGreaterThanOrEqual(textView.textContainerInset.height, visible.height / 2 - 1)
    }

    func testTypewriterScrollingCentersTheLastLineOfAShortDocument() throws {
        controller.load(MarkdownDocument(text: "One.\n\nTwo.\n\nThree."))
        controller.restyleAllNow()
        textView.setSelectedRange(NSRange(location: (textView.string as NSString).length, length: 0))
        textView.typewriterScrolling = true
        let caret = try XCTUnwrap(textView.insertionPointMidY())
        let visible = textView.visibleRect
        XCTAssertLessThan(abs(caret - visible.midY), visible.height * 0.2,
                          "The last line should come to the middle of the editor")

        textView.setSelectedRange(NSRange(location: 0, length: 0))
        let top = try XCTUnwrap(textView.insertionPointMidY())
        XCTAssertLessThan(abs(top - textView.visibleRect.midY), textView.visibleRect.height * 0.2,
                          "The first line should come to the middle of the editor")
    }

    func testTurningTypewriterScrollingOffRestoresTheLayout() throws {
        controller.load(MarkdownDocument(text: "One.\n\nTwo.\n\nThree."))
        controller.restyleAllNow()
        textView.setSelectedRange(NSRange(location: 0, length: 0))
        textView.typewriterScrolling = true
        let centered = try XCTUnwrap(textView.insertionPointMidY())
        textView.typewriterScrolling = false
        XCTAssertEqual(textView.textContainerInset.height, GenkoTextView.verticalInset, accuracy: 0.5)
        let first = try XCTUnwrap(textView.insertionPointMidY())
        XCTAssertLessThan(first, GenkoTextView.verticalInset + 40, "The first line should move back to the top without a click")
        XCTAssertLessThan(first, centered, "The first line should move up when typewriter scrolling is off")
        let caret = try XCTUnwrap(textView.insertionPointMidY())
        XCTAssertTrue(textView.visibleRect.insetBy(dx: 0, dy: -1).contains(CGPoint(x: textView.visibleRect.midX, y: caret)),
                      "The insertion point should stay in view")
    }

    func testFocusModeOffRemovesTheDimming() throws {
        controller.load(MarkdownDocument(text: "First sentence. Second one.\n\nNext paragraph here.\n"))
        controller.restyleAllNow()
        let next = (textView.string as NSString).range(of: "Next").location
        textView.setSelectedRange(NSRange(location: next, length: 0))
        controller.setFocus(.sentence)
        XCTAssertEqual(color(at: 0), textView.palette.focusDimmed, "Focus mode should dim the other sentences")
        XCTAssertNotEqual(color(at: next), textView.palette.focusDimmed,
                          "The focused sentence should keep its own color")
        controller.setFocus(nil)
        let storage = try XCTUnwrap(textView.textStorage)
        var dimmed = false
        storage.enumerateAttribute(.foregroundColor, in: NSRange(location: 0, length: storage.length)) { value, _, _ in
            if (value as? NSColor) == textView.palette.focusDimmed { dimmed = true }
        }
        XCTAssertFalse(dimmed, "Turning focus mode off should remove all dimming")
    }

    func testRestylingKeepsFocusDimming() {
        controller.load(MarkdownDocument(text: "One here. Two **bold** there.\n\nThree.\n"))
        controller.restyleAllNow()
        controller.setFocus(.paragraph)
        textView.setSelectedRange(NSRange(location: 0, length: 0))
        controller.restyleAllNow()
        let three = (textView.string as NSString).range(of: "Three").location
        XCTAssertEqual(color(at: three), textView.palette.focusDimmed, "Restyling shouldn't undo focus mode's dimming")
    }

    private func color(at location: Int) -> NSColor? {
        textView.textStorage?.attribute(.foregroundColor, at: location, effectiveRange: nil) as? NSColor
    }

    func testCountsUpdateAfterLoading() {
        controller.load(MarkdownDocument(text: "One two. Three!\n\nFour."))
        let updated = expectation(description: "counts")
        DispatchQueue.main.asyncAfter(deadline: .now() + 0.5) { updated.fulfill() }
        wait(for: [updated], timeout: 2)
        XCTAssertEqual(controller.counts.words, 4)
        XCTAssertEqual(controller.counts.sentences, 3)
        XCTAssertEqual(controller.counts.paragraphs, 2)
    }
}
