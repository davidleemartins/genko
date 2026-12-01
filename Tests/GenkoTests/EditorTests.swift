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
}
