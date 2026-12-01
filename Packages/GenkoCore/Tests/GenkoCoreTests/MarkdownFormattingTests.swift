import XCTest
@testable import GenkoCore

final class MarkdownFormattingTests: XCTestCase {
    private func apply(_ edit: TextEdit, to text: String) -> (String, String) {
        let result = (text as NSString).replacingCharacters(in: edit.range, with: edit.replacement)
        let selected = (result as NSString).substring(with: edit.selection)
        return (result, selected)
    }

    // MARK: Inline

    func testBoldWrapsSelection() {
        let text = "make this bold"
        let edit = MarkdownFormatting.toggleInline(.bold, in: text as NSString, selection: NSRange(location: 10, length: 4))
        let (result, selected) = apply(edit, to: text)
        XCTAssertEqual(result, "make this **bold**")
        XCTAssertEqual(selected, "bold")
    }

    func testBoldUnwrapsWhenMarkersSurroundSelection() {
        let text = "make **bold** plain"
        let edit = MarkdownFormatting.toggleInline(.bold, in: text as NSString, selection: NSRange(location: 7, length: 4))
        let (result, selected) = apply(edit, to: text)
        XCTAssertEqual(result, "make bold plain")
        XCTAssertEqual(selected, "bold")
    }

    func testBoldUnwrapsWhenSelectionIncludesMarkers() {
        let text = "make **bold** plain"
        let edit = MarkdownFormatting.toggleInline(.bold, in: text as NSString, selection: NSRange(location: 5, length: 8))
        XCTAssertEqual(apply(edit, to: text).0, "make bold plain")
    }

    func testItalicInsertsPlaceholderWithoutSelection() {
        let text = "ab"
        let edit = MarkdownFormatting.toggleInline(.italic, in: text as NSString, selection: NSRange(location: 1, length: 0))
        let (result, selected) = apply(edit, to: text)
        XCTAssertEqual(result, "a*italic text*b")
        XCTAssertEqual(selected, "italic text")
    }

    func testItalicDoesNotStripBoldMarkers() {
        let text = "**bold**"
        let edit = MarkdownFormatting.toggleInline(.italic, in: text as NSString, selection: NSRange(location: 2, length: 4))
        XCTAssertEqual(apply(edit, to: text).0, "***bold***")
    }

    func testWhitespaceStaysOutsideMarkers() {
        let text = "a word here"
        let edit = MarkdownFormatting.toggleInline(.code, in: text as NSString, selection: NSRange(location: 1, length: 6))
        XCTAssertEqual(apply(edit, to: text).0, "a `word` here")
    }

    func testStrikethrough() {
        let text = "gone"
        let edit = MarkdownFormatting.toggleInline(.strikethrough, in: text as NSString, selection: NSRange(location: 0, length: 4))
        XCTAssertEqual(apply(edit, to: text).0, "~~gone~~")
    }

    // MARK: Links

    func testLinkSelectsURLPlaceholder() {
        let text = "see docs"
        let edit = MarkdownFormatting.link(in: text as NSString, selection: NSRange(location: 4, length: 4))
        let (result, selected) = apply(edit, to: text)
        XCTAssertEqual(result, "see [docs](https://)")
        XCTAssertEqual(selected, "https://")
    }

    func testLinkFromURLSelection() {
        let text = "https://example.com"
        let edit = MarkdownFormatting.link(in: text as NSString, selection: NSRange(location: 0, length: 19))
        let (result, _) = apply(edit, to: text)
        XCTAssertEqual(result, "[](https://example.com)")
        XCTAssertEqual(edit.selection, NSRange(location: 1, length: 0))
    }

    func testLinkWithoutSelection() {
        let edit = MarkdownFormatting.link(in: "" as NSString, selection: NSRange(location: 0, length: 0))
        let (result, selected) = apply(edit, to: "")
        XCTAssertEqual(result, "[link text](https://)")
        XCTAssertEqual(selected, "link text")
    }

    // MARK: Line prefixes

    func testHeadingAddsPrefix() {
        let text = "Title\nbody"
        let edit = MarkdownFormatting.toggleLinePrefix(.heading(2), in: text as NSString, selection: NSRange(location: 2, length: 0))
        XCTAssertEqual(apply(edit, to: text).0, "## Title\nbody")
        XCTAssertEqual(edit.selection, NSRange(location: 5, length: 0))
    }

    func testHeadingReplacesOtherLevel() {
        let text = "# Title"
        let edit = MarkdownFormatting.toggleLinePrefix(.heading(3), in: text as NSString, selection: NSRange(location: 7, length: 0))
        XCTAssertEqual(apply(edit, to: text).0, "### Title")
    }

    func testSameHeadingLevelToggles() {
        let text = "## Title"
        let edit = MarkdownFormatting.toggleLinePrefix(.heading(2), in: text as NSString, selection: NSRange(location: 4, length: 0))
        XCTAssertEqual(apply(edit, to: text).0, "Title")
        XCTAssertEqual(edit.selection, NSRange(location: 1, length: 0))
    }

    func testQuoteMultipleLines() {
        let text = "one\ntwo\n"
        let edit = MarkdownFormatting.toggleLinePrefix(.quote, in: text as NSString, selection: NSRange(location: 0, length: 7))
        XCTAssertEqual(apply(edit, to: text).0, "> one\n> two\n")
        let undo = MarkdownFormatting.toggleLinePrefix(.quote, in: "> one\n> two\n" as NSString, selection: NSRange(location: 0, length: 11))
        XCTAssertEqual(apply(undo, to: "> one\n> two\n").0, "one\ntwo\n")
    }

    func testNumberedListNumbersLinesAndSkipsBlanks() {
        let text = "a\n\nb\nc"
        let edit = MarkdownFormatting.toggleLinePrefix(.numberedList, in: text as NSString, selection: NSRange(location: 0, length: 6))
        XCTAssertEqual(apply(edit, to: text).0, "1. a\n\n2. b\n3. c")
    }

    func testBulletsReplaceNumbers() {
        let text = "1. a\n2. b"
        let edit = MarkdownFormatting.toggleLinePrefix(.bulletedList, in: text as NSString, selection: NSRange(location: 0, length: 9))
        XCTAssertEqual(apply(edit, to: text).0, "- a\n- b")
    }

    func testBulletToggleOff() {
        let text = "- a\n* b"
        let edit = MarkdownFormatting.toggleLinePrefix(.bulletedList, in: text as NSString, selection: NSRange(location: 0, length: 7))
        XCTAssertEqual(apply(edit, to: text).0, "a\nb")
    }

    // MARK: Code blocks

    func testCodeBlockWrapsLines() {
        let text = "let a = 1\nlet b = 2\n"
        let edit = MarkdownFormatting.codeBlock(in: text as NSString, selection: NSRange(location: 0, length: 19))
        let (result, selected) = apply(edit, to: text)
        XCTAssertEqual(result, "```\nlet a = 1\nlet b = 2\n```\n")
        XCTAssertEqual(selected, "let a = 1\nlet b = 2")
    }

    func testEmptyCodeBlock() {
        let text = "\n"
        let edit = MarkdownFormatting.codeBlock(in: text as NSString, selection: NSRange(location: 0, length: 0))
        XCTAssertEqual(apply(edit, to: text).0, "```\n\n```\n")
        XCTAssertEqual(edit.selection, NSRange(location: 4, length: 0))
    }
}

final class TableInsertionTests: XCTestCase {
    private func applied(_ edit: TextEdit, to text: String) -> String {
        (text as NSString).replacingCharacters(in: edit.range, with: edit.replacement)
    }

    func testTableInEmptyDocument() {
        let edit = MarkdownFormatting.table(rows: 2, columns: 2, in: "", selection: NSRange(location: 0, length: 0))
        let result = applied(edit, to: "")
        XCTAssertEqual(result, "| Column 1 | Column 2 |\n| --- | --- |\n|   |   |\n|   |   |\n")
        XCTAssertEqual((result as NSString).substring(with: edit.selection), "Column 1")
    }

    func testTableIsSeparatedByBlankLines() {
        let text = "Before\nAfter"
        let edit = MarkdownFormatting.table(rows: 1, columns: 1, in: text as NSString, selection: NSRange(location: 6, length: 0))
        XCTAssertEqual(applied(edit, to: text), "Before\n\n| Column 1 |\n| --- |\n|   |\n\nAfter")
    }

    func testTableSizeIsClamped() {
        let edit = MarkdownFormatting.table(rows: 0, columns: 0, in: "", selection: NSRange(location: 0, length: 0))
        XCTAssertEqual(applied(edit, to: ""), "| Column 1 |\n| --- |\n|   |\n")
    }
}
