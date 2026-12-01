import XCTest
@testable import GenkoCore

final class MarkdownHTMLRendererTests: XCTestCase {
    func testHeadingIncludesSourcePosition() {
        let html = MarkdownHTMLRenderer.render("# Title\n")
        XCTAssertTrue(html.contains("<h1 data-sourcepos=\"1:1-1:7\">Title</h1>"), html)
    }

    func testSourcePositionsCanBeTurnedOff() {
        let html = MarkdownHTMLRenderer.render("# Title\n", options: [])
        XCTAssertEqual(html, "<h1>Title</h1>\n")
    }

    func testEmptyDocumentRendersNothing() {
        XCTAssertEqual(MarkdownHTMLRenderer.render("", options: []), "")
    }

    func testEmphasisAndInlineCode() {
        let html = MarkdownHTMLRenderer.render("*a* **b** `c`", options: [])
        XCTAssertEqual(html, "<p><em>a</em> <strong>b</strong> <code>c</code></p>\n")
    }

    func testTable() {
        let markdown = """
        | A | B |
        |---|---|
        | 1 | 2 |
        """
        let html = MarkdownHTMLRenderer.render(markdown, options: [])
        XCTAssertTrue(html.contains("<table>"), html)
        XCTAssertTrue(html.contains("<th>A</th>"), html)
        XCTAssertTrue(html.contains("<td>2</td>"), html)
    }

    func testStrikethrough() {
        let html = MarkdownHTMLRenderer.render("~~gone~~", options: [])
        XCTAssertTrue(html.contains("<del>gone</del>"), html)
    }

    func testTaskList() {
        let html = MarkdownHTMLRenderer.render("- [x] done\n- [ ] todo\n", options: [])
        XCTAssertTrue(html.contains("type=\"checkbox\""), html)
        XCTAssertTrue(html.contains("checked"), html)
    }

    func testAutolink() {
        let html = MarkdownHTMLRenderer.render("See https://example.com now", options: [])
        XCTAssertTrue(html.contains("<a href=\"https://example.com\">https://example.com</a>"), html)
    }

    func testFootnote() {
        let html = MarkdownHTMLRenderer.render("Text[^1]\n\n[^1]: The note.\n", options: [])
        XCTAssertTrue(html.contains("footnote"), html)
        XCTAssertTrue(html.contains("The note."), html)
    }

    func testRawHTMLIsOmittedByDefault() {
        let html = MarkdownHTMLRenderer.render("<script>alert(1)</script>\n", options: [])
        XCTAssertFalse(html.contains("<script>"), html)
    }

    func testRawHTMLPassesThroughWhenAllowed() {
        let html = MarkdownHTMLRenderer.render("<span>hi</span>\n", options: [.rawHTML])
        XCTAssertTrue(html.contains("<span>hi</span>"), html)
    }

    func testNonASCIIText() {
        let html = MarkdownHTMLRenderer.render("# 原稿\n", options: [])
        XCTAssertEqual(html, "<h1>原稿</h1>\n")
    }
}
