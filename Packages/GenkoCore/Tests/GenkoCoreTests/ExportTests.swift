import XCTest
@testable import GenkoCore

final class ExportTests: XCTestCase {
    // MARK: File names

    func testFileNameReplacesTheMarkdownExtension() {
        XCTAssertEqual(ExportFormat.html.fileName(for: "Notes.md"), "Notes.html")
        XCTAssertEqual(ExportFormat.pdf.fileName(for: "Notes.markdown"), "Notes.pdf")
        XCTAssertEqual(ExportFormat.docx.fileName(for: "Notes.MD"), "Notes.docx")
        XCTAssertEqual(ExportFormat.odt.fileName(for: "Notes"), "Notes.odt")
        XCTAssertEqual(ExportFormat.rtf.fileName(for: "v1.2 draft"), "v1.2 draft.rtf")
        XCTAssertEqual(ExportFormat.html.fileName(for: ""), "Untitled.html")
    }

    func testOnlyTheSystemConversionsAreBasicFormatting() {
        XCTAssertEqual(ExportFormat.allCases.filter(\.isBasicFormatting), [.docx, .rtf, .odt])
        for format in ExportFormat.allCases where format.isBasicFormatting {
            XCTAssertTrue(format.menuTitle.contains("basic formatting"), format.menuTitle)
        }
    }

    // MARK: HTML

    func testFragmentHasNoSourcePositions() {
        let html = ExportHTML.fragment(for: "# Title\n\nSome *words*.\n")
        XCTAssertEqual(html, "<h1>Title</h1>\n<p>Some <em>words</em>.</p>\n")
    }

    func testFragmentLeavesRawHTMLOut() {
        let html = ExportHTML.fragment(for: "<script>alert(1)</script>\n\nText\n")
        XCTAssertFalse(html.contains("<script>"), html)
        XCTAssertTrue(html.contains("<p>Text</p>"), html)
    }

    func testFragmentKeepsMathAsSpans() {
        let html = ExportHTML.fragment(for: "Area $a_1 * b_2$ here.\n")
        XCTAssertTrue(html.contains("<span class=\"math math-inline\">a_1 * b_2</span>"), html)
        XCTAssertTrue(ExportHTML.containsMath("$x$"))
        XCTAssertFalse(ExportHTML.containsMath("It costs 5 dollars."))
    }

    func testStandalonePageHasTitleStyleAndBody() {
        let page = ExportHTML.standalonePage(title: "Tom & Jerry <draft>", body: "<p>Hi</p>", css: "body { color: red; }")
        XCTAssertTrue(page.hasPrefix("<!doctype html>"), page)
        XCTAssertTrue(page.contains("<meta charset=\"utf-8\">"), page)
        XCTAssertTrue(page.contains("<title>Tom &amp; Jerry &lt;draft&gt;</title>"), page)
        XCTAssertTrue(page.contains("<style>\nbody { color: red; }\n</style>"), page)
        XCTAssertTrue(page.contains("<main id=\"content\">\n<p>Hi</p>\n</main>"), page)
        XCTAssertFalse(page.contains("<script"), page)
        XCTAssertFalse(page.contains("<link"), page)
    }

    func testStandalonePageKeepsCSSInsideItsStyleElement() {
        let page = ExportHTML.standalonePage(title: "T", body: "", css: "a{} </style><script>x</script>")
        XCTAssertEqual(page.components(separatedBy: "</style>").count, 2, page)
    }

    func testEscape() {
        XCTAssertEqual(ExportHTML.escape(#"<a href="x">&</a>"#), "&lt;a href=&quot;x&quot;&gt;&amp;&lt;/a&gt;")
    }

    // MARK: Fonts

    func testInlineFontsReplacesEachSourceList() {
        let css = #"@font-face{font-family:A;src:url(fonts/KaTeX_A.woff2) format("woff2"),url(fonts/KaTeX_A.woff) format("woff"),url(fonts/KaTeX_A.ttf) format("truetype")}"#
            + #"@font-face{font-family:B;src:url(fonts/KaTeX_B.woff2) format("woff2"),url(fonts/KaTeX_B.ttf) format("truetype");font-weight:700}"#
        let fonts = ["KaTeX_A.woff2": Data([1, 2, 3]), "KaTeX_B.woff2": Data([4, 5])]
        let result = ExportHTML.inlineFonts(in: css) { fonts[$0] }
        XCTAssertTrue(result.contains(#"src:url(data:font/woff2;base64,AQID) format("woff2")}"#), result)
        XCTAssertTrue(result.contains(#"src:url(data:font/woff2;base64,BAU=) format("woff2");font-weight:700}"#), result)
        XCTAssertFalse(result.contains("fonts/"), result)
    }

    func testInlineFontsLeavesAMissingFontAlone() {
        let css = #"src:url(fonts/KaTeX_C.woff2) format("woff2"),url(fonts/KaTeX_C.woff) format("woff")"#
        XCTAssertEqual(ExportHTML.inlineFonts(in: css) { _ in nil }, css)
    }

    // MARK: Rich text

    func testRichTextShowsTaskListBoxesAsSymbols() {
        let html = RichTextHTML.page(for: "- [x] Done\n- [ ] To do\n")
        XCTAssertFalse(html.contains("<input"), html)
        XCTAssertTrue(html.contains("☑ Done"), html)
        XCTAssertTrue(html.contains("☐ To do"), html)
    }

    func testRichTextShowsMathAsTeX() {
        let html = RichTextHTML.page(for: "Area $\\pi r^2$.\n\n$$\nx = 1\n$$\n")
        XCTAssertTrue(html.contains("<span class=\"math\">$\\pi r^2$</span>"), html)
        XCTAssertTrue(html.contains("<span class=\"math\">$$"), html)
        XCTAssertTrue(html.contains("x = 1"), html)
    }

    func testRichTextPageHasStylesAndBody() {
        let html = RichTextHTML.page(for: "# Title\n")
        XCTAssertTrue(html.contains("<style>"), html)
        XCTAssertTrue(html.contains("<h1>Title</h1>"), html)
    }
}
