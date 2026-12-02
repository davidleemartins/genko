import AppKit
import GenkoCore
import PDFKit
import XCTest
@testable import Genko

/// Writes each export format and reads the result back.
@MainActor
final class DocumentExportTests: XCTestCase {
    private var folder: URL!
    private var window: NSWindow!

    override func setUp() async throws {
        Preferences.registerDefaults()
        folder = FileManager.default.temporaryDirectory.appendingPathComponent("GenkoExportTests-\(UUID().uuidString)")
        try FileManager.default.createDirectory(at: folder, withIntermediateDirectories: true)
        window = NSWindow(contentRect: NSRect(x: 0, y: 0, width: 600, height: 500), styleMask: [.titled], backing: .buffered, defer: false)
        window.isReleasedWhenClosed = false
        window.orderFront(nil)
    }

    override func tearDown() async throws {
        window.orderOut(nil)
        window = nil
        try? FileManager.default.removeItem(at: folder)
    }

    private var sample: String {
        let url = URL(fileURLWithPath: #filePath)
            .deletingLastPathComponent().deletingLastPathComponent().deletingLastPathComponent()
            .appendingPathComponent("TestFixtures/sample.md")
        return (try? String(contentsOf: url, encoding: .utf8)) ?? ""
    }

    private func exporter(for markdown: String) -> DocumentExporter {
        let exporter = DocumentExporter()
        exporter.text = { markdown }
        exporter.window = { [weak self] in self?.window }
        exporter.fileURL = folder.appendingPathComponent("sample.md")
        return exporter
    }

    // MARK: HTML

    func testHTMLIsAStandalonePage() async throws {
        let data = try await exporter(for: sample).standaloneHTML(for: sample)
        let html = try XCTUnwrap(String(data: data, encoding: .utf8))
        XCTAssertTrue(html.hasPrefix("<!doctype html>"))
        XCTAssertTrue(html.contains("<title>sample</title>"), "The title isn't the document's name")
        XCTAssertTrue(html.contains("A Quiet Place to Write"))
        XCTAssertTrue(html.contains("--page:"), "Genko's styles aren't built in")
        XCTAssertFalse(html.contains("genko://"), "The page still points at the app's files")
        XCTAssertFalse(html.contains("<script"), "The page needs no scripts")
        XCTAssertFalse(html.contains("data-sourcepos"), "Editor source positions leaked into the page")
        XCTAssertTrue(html.contains("class=\"katex"), "Math wasn't laid out with KaTeX")
        XCTAssertTrue(html.contains("data:font/woff2;base64,"), "KaTeX's fonts aren't built in")
        XCTAssertFalse(html.contains("url(fonts/"), "Some KaTeX fonts still point at files")
    }

    func testHTMLWithoutMathLeavesKaTeXOut() async throws {
        let markdown = "# Plain\n\nNo math here.\n"
        let data = try await exporter(for: markdown).standaloneHTML(for: markdown)
        let html = try XCTUnwrap(String(data: data, encoding: .utf8))
        XCTAssertTrue(html.contains("<h1>Plain</h1>"), html)
        XCTAssertFalse(html.contains("KaTeX_"), "KaTeX's styles were added to a page with no math")
    }

    /// The README says HTML export links pictures by their own paths and doesn't
    /// build them into the page.
    func testHTMLLinksPicturesByTheirPath() async throws {
        try copyHorizon(to: "pictures")
        let markdown = "# Pictures\n\n![Horizon](pictures/horizon.png)\n"
        let data = try await exporter(for: markdown).standaloneHTML(for: markdown)
        let html = try XCTUnwrap(String(data: data, encoding: .utf8))
        XCTAssertTrue(html.contains("src=\"pictures/horizon.png\""), "The picture's path changed: \(html.suffix(400))")
        XCTAssertFalse(html.contains("data:image"), "The picture was built into the page")
    }

    // MARK: PDF

    func testPDFIsSplitIntoPages() async throws {
        var markdown = "# Long Document\n\n"
        for number in 1...150 {
            markdown += "Paragraph \(number). The quick brown fox jumps over the lazy dog, again and again, to fill the page.\n\n"
        }
        let url = folder.appendingPathComponent("long.pdf")
        try await exporter(for: markdown).writePDF(for: markdown, to: url, window: window)
        let pdf = try XCTUnwrap(PDFDocument(url: url), "No PDF was written")
        XCTAssertGreaterThanOrEqual(pdf.pageCount, 3, "The PDF isn't split into pages")
        let first = pdf.page(at: 0)?.string ?? ""
        let last = pdf.page(at: pdf.pageCount - 1)?.string ?? ""
        XCTAssertTrue(first.contains("Long Document"), "The first page doesn't start the document: \(first.prefix(200))")
        XCTAssertTrue(last.contains("Paragraph 150"), "The last page doesn't end the document: \(last.suffix(200))")
        let size = try XCTUnwrap(pdf.page(at: 0)?.bounds(for: .mediaBox).size)
        XCTAssertLessThan(size.height, 1300, "The PDF is one long page, not paper-sized pages")
    }

    func testPDFOfTheSampleHasItsText() async throws {
        let url = folder.appendingPathComponent("sample.pdf")
        try await exporter(for: sample).writePDF(for: sample, to: url, window: window)
        let pdf = try XCTUnwrap(PDFDocument(url: url), "No PDF was written")
        XCTAssertTrue((pdf.string ?? "").contains("A Quiet Place to Write"), "The PDF has no text")
    }

    // MARK: Basic formatting

    func testWordRTFAndOpenDocumentKeepTheText() throws {
        let types: [(ExportFormat, NSAttributedString.DocumentType, [UInt8])] = [
            (.docx, .officeOpenXML, Array("PK".utf8)),
            (.rtf, .rtf, Array("{\\rtf".utf8)),
            (.odt, .openDocument, Array("PK".utf8)),
        ]
        for (format, type, magic) in types {
            let data = try DocumentExporter.richTextData(for: sample, folder: folder, format: format)
            XCTAssertEqual(Array(data.prefix(magic.count)), magic, "\(format) doesn't look like a \(format) file")
            let readBack = try NSAttributedString(data: data, options: [.documentType: type], documentAttributes: nil)
            XCTAssertTrue(readBack.string.contains("A Quiet Place to Write"), "\(format) lost the heading")
            XCTAssertTrue(readBack.string.contains("step back"), "\(format) lost the body text")
            XCTAssertFalse(readBack.string.contains("**"), "\(format) shows Markdown marks instead of formatting")
            XCTAssertTrue(hasBold(readBack, around: "step back"), "\(format) lost the bold text")
        }
    }

    func testRichTextShowsTaskBoxes() throws {
        let attributed = try XCTUnwrap(DocumentExporter.attributedString(for: "- [x] Done\n- [ ] Next\n", folder: nil))
        XCTAssertTrue(attributed.string.contains("☑ Done"), attributed.string)
        XCTAssertTrue(attributed.string.contains("☐ Next"), attributed.string)
    }

    /// Reports, for each basic-formatting output, whether the picture survives.
    /// Temporary and meant to fail: run once on CI to learn what macOS does, then pin it.
    func testBasicFormattingPictureReport() throws {
        try copyHorizon(to: nil)
        var report: [String] = []
        let markdown = "Before the picture.\n\n![Horizon](horizon.png)\n\nAfter the picture.\n"
        let attributed = try XCTUnwrap(DocumentExporter.attributedString(for: markdown, folder: folder))
        report.append("PICTURE-REPORT attributed attachments=\(attachmentCount(attributed))")
        let types: [(ExportFormat, NSAttributedString.DocumentType)] = [(.docx, .officeOpenXML), (.rtf, .rtf), (.odt, .openDocument)]
        for (format, type) in types {
            let data = try DocumentExporter.richTextData(for: markdown, folder: folder, format: format)
            let readBack = try NSAttributedString(data: data, options: [.documentType: type], documentAttributes: nil)
            let rawHasImage = data.range(of: Data("media/".utf8)) != nil || data.range(of: Data("Pictures/".utf8)) != nil
                || data.range(of: Data("\\pict".utf8)) != nil
            report.append("PICTURE-REPORT \(format) bytes=\(data.count) readBackAttachments=\(attachmentCount(readBack)) rawImageMarker=\(rawHasImage)")
        }
        let rtfd = try attributed.data(from: NSRange(location: 0, length: attributed.length), documentAttributes: [.documentType: NSAttributedString.DocumentType.rtf])
        report.append("PICTURE-REPORT pasteboardRTF bytes=\(rtfd.count) pict=\(rtfd.range(of: Data("\\pict".utf8)) != nil)")
        report.append("PICTURE-REPORT pasteboardHTML=\(ExportHTML.fragment(for: markdown))")
        // CI hides printed output, so the report goes out as a failure message.
        XCTFail(report.joined(separator: " | "))
    }

    private func attachmentCount(_ text: NSAttributedString) -> Int {
        var count = 0
        text.enumerateAttribute(.attachment, in: NSRange(location: 0, length: text.length)) { value, _, _ in
            if value != nil { count += 1 }
        }
        return count
    }

    private func copyHorizon(to subfolder: String?) throws {
        let source = URL(fileURLWithPath: #filePath)
            .deletingLastPathComponent().deletingLastPathComponent().deletingLastPathComponent()
            .appendingPathComponent("TestFixtures/horizon.png")
        var destination: URL = folder
        if let subfolder {
            destination = folder.appendingPathComponent(subfolder)
            try FileManager.default.createDirectory(at: destination, withIntermediateDirectories: true)
        }
        try FileManager.default.copyItem(at: source, to: destination.appendingPathComponent("horizon.png"))
    }

    private func hasBold(_ text: NSAttributedString, around phrase: String) -> Bool {
        let range = (text.string as NSString).range(of: phrase)
        guard range.location != NSNotFound else { return false }
        guard let font = text.attribute(.font, at: range.location, effectiveRange: nil) as? NSFont else { return false }
        return font.fontDescriptor.symbolicTraits.contains(.bold)
    }

    // MARK: Copy

    func testCopyAsHTMLAndRichText() throws {
        let exporter = exporter(for: sample)
        exporter.copyAsHTML()
        let html = NSPasteboard.general.string(forType: .string) ?? ""
        XCTAssertTrue(html.contains("<h1>A Quiet Place to Write</h1>"), html.prefix(200).description)

        exporter.selectedText = { "Some **bold** words" }
        exporter.copyAsRichText()
        let rtf = try XCTUnwrap(NSPasteboard.general.data(forType: .rtf), "Copy as Rich Text put no RTF on the clipboard")
        let readBack = try NSAttributedString(data: rtf, options: [.documentType: NSAttributedString.DocumentType.rtf], documentAttributes: nil)
        XCTAssertTrue(readBack.string.contains("Some bold words"), readBack.string)
        XCTAssertTrue(hasBold(readBack, around: "bold"), "Copy as Rich Text lost the bold")
        XCTAssertEqual(NSPasteboard.general.string(forType: .string)?.trimmingCharacters(in: .whitespacesAndNewlines), "Some bold words")
    }
}
