import XCTest
@testable import GenkoCore

final class MarkdownStylerTests: XCTestCase {
    // MARK: Helpers

    private func runs(_ text: String) -> [StyledRun] {
        MarkdownStyler.runs(for: text)
    }

    /// The style of the character at the first occurrence of `needle` (plus `offset`).
    private func style(of needle: String, offset: Int = 0, in text: String, runs: [StyledRun]? = nil) -> TextStyle {
        let location = (text as NSString).range(of: needle).location
        XCTAssertNotEqual(location, NSNotFound, "\(needle) not in text")
        return style(at: location + offset, runs: runs ?? self.runs(text))
    }

    private func style(at offset: Int, runs: [StyledRun]) -> TextStyle {
        for run in runs where NSLocationInRange(offset, run.range) {
            return run.style
        }
        XCTFail("No run covers offset \(offset)")
        return .plain
    }

    private func assertCoversWholeText(_ runs: [StyledRun], length: Int, file: StaticString = #filePath, line: UInt = #line) {
        var position = 0
        for run in runs {
            XCTAssertEqual(run.range.location, position, "gap or overlap in \(runs)", file: file, line: line)
            XCTAssertGreaterThan(run.range.length, 0, file: file, line: line)
            position = NSMaxRange(run.range)
        }
        XCTAssertEqual(position, length, file: file, line: line)
    }

    // MARK: Coverage

    func testEmptyTextHasNoRuns() {
        XCTAssertEqual(runs(""), [])
    }

    func testPlainTextIsOneRun() {
        let text = "Just a sentence."
        XCTAssertEqual(runs(text), [StyledRun(range: NSRange(location: 0, length: 16), style: .plain)])
    }

    func testRunsCoverTextWithoutGaps() {
        let text = "# Title\n\nSome *em* and **strong** with `code`.\n\n> quote\n\n- item\n"
        assertCoversWholeText(runs(text), length: (text as NSString).length)
    }

    func testAdjacentEqualRunsAreMerged() {
        let result = runs("plain **bold** plain")
        for (previous, next) in zip(result, result.dropFirst()) {
            XCTAssertNotEqual(previous.style, next.style)
        }
    }

    // MARK: Headings

    func testATXHeading() {
        let text = "## Section title\n\nBody"
        XCTAssertEqual(style(of: "S", in: text).headingLevel, 2)
        let hashes = style(of: "##", in: text)
        XCTAssertEqual(hashes.headingLevel, 2)
        XCTAssertTrue(hashes.traits.contains(.syntaxMark))
        XCTAssertFalse(style(of: "S", in: text).traits.contains(.syntaxMark))
        XCTAssertEqual(style(of: "Body", in: text), .plain)
    }

    func testHeadingClosingHashesAreDimmed() {
        let text = "# Title #"
        XCTAssertTrue(style(of: "#", offset: 8, in: text).traits.contains(.syntaxMark))
        XCTAssertFalse(style(of: "Title", in: text).traits.contains(.syntaxMark))
    }

    func testSetextHeading() {
        let text = "Title\n=====\n"
        XCTAssertEqual(style(of: "Title", in: text).headingLevel, 1)
        XCTAssertTrue(style(of: "===", in: text).traits.contains(.syntaxMark))
    }

    func testAllHeadingLevels() {
        for level in 1...6 {
            let text = String(repeating: "#", count: level) + " Heading"
            XCTAssertEqual(style(of: "Heading", in: text).headingLevel, level)
        }
    }

    // MARK: Inline

    func testEmphasisMarksAreDimmed() {
        let text = "a *word* b"
        XCTAssertEqual(style(of: "*", in: text).traits, [.emphasis, .syntaxMark])
        XCTAssertEqual(style(of: "word", in: text).traits, [.emphasis])
        XCTAssertEqual(style(of: "*", offset: 5, in: text).traits, [.emphasis, .syntaxMark])
        XCTAssertEqual(style(of: " b", offset: 1, in: text), .plain)
    }

    func testUnderscoreEmphasis() {
        let text = "_word_"
        XCTAssertEqual(style(at: 0, runs: runs(text)).traits, [.emphasis, .syntaxMark])
        XCTAssertEqual(style(at: 1, runs: runs(text)).traits, [.emphasis])
    }

    func testStrong() {
        let text = "**bold**"
        let result = runs(text)
        XCTAssertEqual(style(at: 0, runs: result).traits, [.strong, .syntaxMark])
        XCTAssertEqual(style(at: 1, runs: result).traits, [.strong, .syntaxMark])
        XCTAssertEqual(style(at: 2, runs: result).traits, [.strong])
        XCTAssertEqual(style(at: 6, runs: result).traits, [.strong, .syntaxMark])
    }

    func testBoldItalic() {
        let text = "***both***"
        let inner = style(of: "both", in: text)
        XCTAssertTrue(inner.traits.contains(.strong))
        XCTAssertTrue(inner.traits.contains(.emphasis))
        XCTAssertFalse(inner.traits.contains(.syntaxMark))
        XCTAssertTrue(style(at: 0, runs: runs(text)).traits.contains(.syntaxMark))
        XCTAssertTrue(style(at: 2, runs: runs(text)).traits.contains(.syntaxMark))
    }

    func testStrikethrough() {
        let text = "~~gone~~"
        XCTAssertEqual(style(at: 0, runs: runs(text)).traits, [.strikethrough, .syntaxMark])
        XCTAssertEqual(style(of: "gone", in: text).traits, [.strikethrough])
    }

    func testInlineCode() {
        let text = "use `let x` here"
        XCTAssertEqual(style(of: "`", in: text).traits, [.inlineCode, .syntaxMark])
        XCTAssertEqual(style(of: "let", in: text).traits, [.inlineCode])
        XCTAssertEqual(style(of: "here", in: text), .plain)
    }

    func testDoubleBacktickCode() {
        let text = "``a ` b``"
        let result = runs(text)
        XCTAssertTrue(style(at: 1, runs: result).traits.contains(.syntaxMark))
        XCTAssertEqual(style(at: 2, runs: result).traits, [.inlineCode])
        XCTAssertEqual(style(at: 4, runs: result).traits, [.inlineCode])
    }

    func testEmphasisInsideCodeIsNotStyled() {
        let text = "`*not em*`"
        XCTAssertFalse(style(of: "not", in: text).traits.contains(.emphasis))
    }

    // MARK: Links

    func testInlineLink() {
        let text = "see [the site](https://example.com) now"
        XCTAssertEqual(style(of: "[", in: text).traits, [.link, .syntaxMark])
        XCTAssertEqual(style(of: "the site", in: text).traits, [.link])
        let bracket = style(of: "](", in: text).traits
        XCTAssertTrue(bracket.contains(.syntaxMark))
        XCTAssertFalse(bracket.contains(.linkDestination))
        XCTAssertEqual(style(of: "https", in: text).traits, [.link, .syntaxMark, .linkDestination])
        XCTAssertEqual(style(of: "now", in: text), .plain)
    }

    func testImage() {
        let text = "![alt text](pic.png)"
        XCTAssertTrue(style(at: 0, runs: runs(text)).traits.contains(.syntaxMark))
        XCTAssertTrue(style(at: 1, runs: runs(text)).traits.contains(.syntaxMark))
        XCTAssertEqual(style(of: "alt", in: text).traits, [.link])
        XCTAssertTrue(style(of: "pic", in: text).traits.contains(.linkDestination))
    }

    func testAngleBracketAutolink() {
        let text = "<https://example.com>"
        let result = runs(text)
        XCTAssertEqual(style(at: 0, runs: result).traits, [.link, .syntaxMark])
        XCTAssertEqual(style(at: 1, runs: result).traits, [.link])
        XCTAssertEqual(style(at: 20, runs: result).traits, [.link, .syntaxMark])
    }

    func testBareLink() {
        let text = "Go to https://example.com/path."
        XCTAssertEqual(style(of: "https", in: text).traits, [.link])
        XCTAssertEqual(style(of: "path", in: text).traits, [.link])
        let period = (text as NSString).length - 1
        XCTAssertEqual(style(at: period, runs: runs(text)), .plain)
    }

    // MARK: Blocks

    func testBlockQuote() {
        let text = "> quoted\n> more\n"
        XCTAssertEqual(style(of: ">", in: text).traits, [.blockQuote, .syntaxMark])
        XCTAssertEqual(style(of: "quoted", in: text).traits, [.blockQuote])
        XCTAssertEqual(style(of: "> more", in: text).traits, [.blockQuote, .syntaxMark])
    }

    func testBulletList() {
        let text = "- one\n- two\n"
        XCTAssertEqual(style(of: "-", in: text).traits, [.listMarker])
        XCTAssertEqual(style(of: "one", in: text), .plain)
    }

    func testNumberedList() {
        let text = "1. one\n2. two\n"
        XCTAssertEqual(style(of: "1.", in: text).traits, [.listMarker])
        XCTAssertEqual(style(of: ".", offset: 0, in: text).traits, [.listMarker])
        XCTAssertEqual(style(of: "two", in: text), .plain)
    }

    func testTaskList() {
        let text = "- [x] done\n"
        XCTAssertEqual(style(of: "[x]", in: text).traits, [.listMarker])
        XCTAssertEqual(style(of: "done", in: text), .plain)
    }

    func testFencedCodeBlock() {
        let text = "```swift\nlet *x* = 1\n```\nafter"
        XCTAssertEqual(style(of: "```swift", in: text).traits, [.codeBlock, .syntaxMark])
        XCTAssertEqual(style(of: "let", in: text).traits, [.codeBlock])
        XCTAssertFalse(style(of: "x", in: text).traits.contains(.emphasis))
        XCTAssertEqual(style(of: "```\na", in: text).traits, [.codeBlock, .syntaxMark])
        XCTAssertEqual(style(of: "after", in: text), .plain)
    }

    func testIndentedCodeBlock() {
        let text = "para\n\n    code line\n"
        XCTAssertEqual(style(of: "code", in: text).traits, [.codeBlock])
    }

    func testThematicBreak() {
        let text = "above\n\n---\n\nbelow"
        XCTAssertEqual(style(of: "---", in: text).traits, [.thematicBreak, .syntaxMark])
    }

    func testTable() {
        let text = "| A | B |\n|---|---|\n| 1 | 2 |\n"
        XCTAssertEqual(style(of: "|", in: text).traits, [.table, .syntaxMark])
        XCTAssertEqual(style(of: "A", in: text).traits, [.table])
        XCTAssertEqual(style(of: "|---", in: text).traits, [.table, .syntaxMark])
    }

    func testInlineHTMLIsDimmed() {
        let text = "a <b>tag</b> here"
        XCTAssertTrue(style(of: "<b>", in: text).traits.contains(.syntaxMark))
        XCTAssertEqual(style(of: "tag", in: text), .plain)
    }

    // MARK: Offsets

    func testNonASCIIOffsets() {
        // Each emoji is two UTF-16 units; "é" is one. Offsets must stay aligned.
        let text = "é 😀😀 *em* 原稿 **st**"
        XCTAssertEqual(style(of: "em", in: text).traits, [.emphasis])
        XCTAssertEqual(style(of: "st", in: text).traits, [.strong])
        XCTAssertEqual(style(of: "原稿", in: text), .plain)
    }

    func testWindowsLineEndings() {
        let text = "# One\r\n\r\nsome *em*\r\n"
        XCTAssertEqual(style(of: "One", in: text).headingLevel, 1)
        XCTAssertEqual(style(of: "em", offset: 0, in: text).traits, [.emphasis])
        assertCoversWholeText(runs(text), length: (text as NSString).length)
    }

    func testChunkOffsetsAreShifted() {
        let text = "first\n\nsecond *em*\n" as NSString
        let chunk = NSRange(location: 7, length: text.length - 7)
        let result = MarkdownStyler.runs(for: text, in: chunk)
        XCTAssertEqual(result.first?.range.location, 7)
        XCTAssertEqual(style(at: text.range(of: "em").location + 1, runs: result).traits, [.emphasis])
        XCTAssertEqual(result.last.map { NSMaxRange($0.range) }, text.length)
    }
}
