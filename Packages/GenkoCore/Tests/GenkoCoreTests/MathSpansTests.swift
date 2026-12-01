import XCTest
@testable import GenkoCore

final class MathSpansTests: XCTestCase {
    private func protect(_ text: String) -> (String, [MathSpans.Span]) {
        let result = MathSpans.protect(text)
        return (result.text, result.spans)
    }

    func testInlineMath() {
        let (text, spans) = protect("Area is $\\pi r^2$ here.")
        XCTAssertEqual(spans, [MathSpans.Span(tex: "\\pi r^2", isDisplay: false)])
        XCTAssertEqual(text, "Area is GENKOMATHq0Z here.")
    }

    func testUnderscoresInMathAreNotEmphasis() {
        let html = PreviewRenderer.html(for: "Let $a_1 * b_2$ and $c_3$ be.")
        XCTAssertFalse(html.contains("<em>"))
        XCTAssertTrue(html.contains("<span class=\"math math-inline\">a_1 * b_2</span>"))
        XCTAssertTrue(html.contains("<span class=\"math math-inline\">c_3</span>"))
    }

    func testPricesStayText() {
        let (text, spans) = protect("It costs $5 and $10 today.")
        XCTAssertTrue(spans.isEmpty)
        XCTAssertEqual(text, "It costs $5 and $10 today.")
    }

    func testOpeningDollarFollowedBySpaceIsText() {
        XCTAssertTrue(protect("a $ b $ c").1.isEmpty)
    }

    func testEscapedDollarIsText() {
        let (text, spans) = protect("Not \\$math$ here")
        XCTAssertTrue(spans.isEmpty)
        XCTAssertEqual(text, "Not \\$math$ here")
    }

    func testDisplayMathKeepsLineCount() {
        let source = "Before\n\n$$\nx^2 + y^2\n$$\n\nAfter\n"
        let (text, spans) = protect(source)
        XCTAssertEqual(spans, [MathSpans.Span(tex: "x^2 + y^2", isDisplay: true)])
        XCTAssertEqual(text.filter { $0 == "\n" }.count, source.filter { $0 == "\n" }.count)

        let html = PreviewRenderer.html(for: source)
        XCTAssertTrue(html.contains("<span class=\"math math-display\">x^2 + y^2</span>"), html)
        // "After" is still on line 7.
        XCTAssertTrue(html.contains("<p data-sourcepos=\"7:1-7:5\">After</p>"), html)
    }

    func testMathInCodeIsLeftAlone() {
        let source = "Use `$x$` or\n\n```\n$y$\n```\n\n    $z$\n"
        let (text, spans) = protect(source)
        XCTAssertTrue(spans.isEmpty)
        XCTAssertEqual(text, source)
    }

    func testMathDoesNotCrossBlankLines() {
        XCTAssertTrue(protect("$a\n\nb$").1.isEmpty)
        XCTAssertTrue(protect("$$a\n\nb$$").1.isEmpty)
    }

    func testTexIsEscaped() {
        let html = PreviewRenderer.html(for: "$a < b$")
        XCTAssertTrue(html.contains(">a &lt; b</span>"), html)
    }

    func testNoMathIsUnchanged() {
        let source = "# Plain\n\nNo math at all.\n"
        XCTAssertEqual(PreviewRenderer.html(for: source), MarkdownHTMLRenderer.render(source))
    }
}
