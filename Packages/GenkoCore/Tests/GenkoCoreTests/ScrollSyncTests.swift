import XCTest
@testable import GenkoCore

final class ScrollSyncTests: XCTestCase {
    // Lines 1-2 at 0-40, lines 4-9 at 60-180, line 12 at 220-240.
    private let blocks = [
        ScrollSync.Block(startLine: 1, endLine: 2, top: 0, height: 40),
        ScrollSync.Block(startLine: 4, endLine: 9, top: 60, height: 120),
        ScrollSync.Block(startLine: 12, endLine: 12, top: 220, height: 20),
    ]

    func testParsesSourcePos() {
        XCTAssertEqual(ScrollSync.lines(fromSourcePos: "3:1-5:12")?.start, 3)
        XCTAssertEqual(ScrollSync.lines(fromSourcePos: "3:1-5:12")?.end, 5)
        XCTAssertNil(ScrollSync.lines(fromSourcePos: "nonsense"))
        XCTAssertNil(ScrollSync.lines(fromSourcePos: "5:1-3:1"))
    }

    func testStartOfBlock() {
        XCTAssertEqual(ScrollSync.offset(forLine: 1, blocks: blocks), 0)
        XCTAssertEqual(ScrollSync.offset(forLine: 4, blocks: blocks), 60)
        XCTAssertEqual(ScrollSync.offset(forLine: 12, blocks: blocks), 220)
    }

    func testInsideBlockMovesEvenly() {
        // Six lines over 120 px: 20 px a line.
        XCTAssertEqual(ScrollSync.offset(forLine: 7, blocks: blocks), 120)
        XCTAssertEqual(ScrollSync.offset(forLine: 7.5, blocks: blocks), 130)
        XCTAssertEqual(ScrollSync.offset(forLine: 2.5, blocks: blocks), 30)
    }

    func testGapBetweenBlocks() {
        // Line 3 is the blank line between the first two blocks (40 to 60).
        XCTAssertEqual(ScrollSync.offset(forLine: 3, blocks: blocks), 40)
        XCTAssertEqual(ScrollSync.offset(forLine: 3.5, blocks: blocks), 50)
        // Lines 10-11 lead from 180 to 220.
        XCTAssertEqual(ScrollSync.offset(forLine: 11, blocks: blocks), 200)
    }

    func testPastTheEnd() {
        XCTAssertEqual(ScrollSync.offset(forLine: 40, blocks: blocks), 240)
    }

    func testBlocksOutOfOrderAndEmpty() {
        XCTAssertEqual(ScrollSync.offset(forLine: 7, blocks: blocks.reversed()), 120)
        XCTAssertEqual(ScrollSync.offset(forLine: 7, blocks: []), 0)
    }

    func testBeforeFirstBlock() {
        let late = [ScrollSync.Block(startLine: 5, endLine: 5, top: 80, height: 20)]
        XCTAssertEqual(ScrollSync.offset(forLine: 1, blocks: late), 0)
        XCTAssertEqual(ScrollSync.offset(forLine: 3, blocks: late), 40)
    }

    func testLineStartsAndLookup() {
        let text = "one\ntwo\r\nthree\rfour" as NSString
        let starts = ScrollSync.lineStarts(in: text)
        XCTAssertEqual(starts, [0, 4, 9, 15])
        XCTAssertEqual(ScrollSync.line(atUTF16Offset: 0, lineStarts: starts), 1)
        XCTAssertEqual(ScrollSync.line(atUTF16Offset: 5, lineStarts: starts), 2)
        XCTAssertEqual(ScrollSync.line(atUTF16Offset: 9, lineStarts: starts), 3)
        XCTAssertEqual(ScrollSync.line(atUTF16Offset: 100, lineStarts: starts), 4)
    }

    func testLineStartsMatchCmarkLines() {
        // cmark's line numbers should match ours on the same text.
        let source = "# Title\r\n\r\nPara one\r\n\r\nPara two\n"
        let html = MarkdownHTMLRenderer.render(source)
        XCTAssertTrue(html.contains("data-sourcepos=\"5:1-5:8\""), html)
        let starts = ScrollSync.lineStarts(in: source as NSString)
        let paraTwo = (source as NSString).range(of: "Para two").location
        XCTAssertEqual(ScrollSync.line(atUTF16Offset: paraTwo, lineStarts: starts), 5)
    }
}
