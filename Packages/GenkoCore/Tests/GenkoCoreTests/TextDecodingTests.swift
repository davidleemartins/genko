import XCTest
@testable import GenkoCore

final class TextDecodingTests: XCTestCase {
    func testEmptyData() {
        XCTAssertEqual(TextDecoding.decode(Data()), "")
    }

    func testUTF8() {
        XCTAssertEqual(TextDecoding.decode(Data("café 原稿".utf8)), "café 原稿")
    }

    func testUTF8ByteOrderMarkIsDropped() {
        let data = Data([0xEF, 0xBB, 0xBF]) + Data("# Hi".utf8)
        XCTAssertEqual(TextDecoding.decode(data), "# Hi")
    }

    func testUTF16WithByteOrderMark() throws {
        let data = try XCTUnwrap("hello".data(using: .utf16))
        XCTAssertEqual(TextDecoding.decode(data), "hello")
    }

    func testWindows1252Fallback() {
        // "café" with é as the single Windows-1252 byte 0xE9, which isn't valid UTF-8.
        let data = Data([0x63, 0x61, 0x66, 0xE9])
        XCTAssertEqual(TextDecoding.decode(data), "café")
    }

    func testBinaryDataIsRejected() {
        XCTAssertNil(TextDecoding.decode(Data([0x89, 0x50, 0x00, 0x47, 0xFF])))
    }

    func testEncodeIsUTF8WithoutByteOrderMark() {
        XCTAssertEqual(TextDecoding.encode("é"), Data([0xC3, 0xA9]))
    }

    func testRoundTrip() {
        let text = "Line one\r\nLine two\n\tTabbed 原稿"
        XCTAssertEqual(TextDecoding.decode(TextDecoding.encode(text)), text)
    }
}
