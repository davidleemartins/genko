import XCTest
import UniformTypeIdentifiers
@testable import Genko

final class MarkdownDocumentTests: XCTestCase {
    func testNewDocumentIsEmpty() {
        XCTAssertEqual(MarkdownDocument().text, "")
    }

    func testReadsAndWritesUTF8() throws {
        let document = try MarkdownDocument(data: Data("# 原稿\n\nHello".utf8))
        XCTAssertEqual(document.text, "# 原稿\n\nHello")
        XCTAssertEqual(document.data(), Data("# 原稿\n\nHello".utf8))
    }

    func testRejectsBinaryData() {
        XCTAssertThrowsError(try MarkdownDocument(data: Data([0x00, 0xFF, 0x00, 0xD8])))
    }

    func testOpensMarkdownAndPlainText() {
        let identifiers = MarkdownDocument.readableContentTypes.map(\.identifier)
        XCTAssertEqual(identifiers, ["net.daringfireball.markdown", "public.plain-text"])
    }

    func testInfoPlistDeclaresMarkdownExtensions() throws {
        let info = try XCTUnwrap(Bundle.main.infoDictionary)
        XCTAssertEqual(info["CFBundleIdentifier"] as? String, "com.davidleemartins.genko")

        let imported = try XCTUnwrap(info["UTImportedTypeDeclarations"] as? [[String: Any]])
        let markdown = try XCTUnwrap(imported.first { $0["UTTypeIdentifier"] as? String == "net.daringfireball.markdown" })
        let tags = try XCTUnwrap(markdown["UTTypeTagSpecification"] as? [String: Any])
        let extensions = try XCTUnwrap(tags["public.filename-extension"] as? [String])
        XCTAssertEqual(Set(extensions), ["md", "markdown"])
    }
}
