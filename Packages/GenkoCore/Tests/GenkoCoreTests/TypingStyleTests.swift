import XCTest
@testable import GenkoCore

final class TypingStyleTests: XCTestCase {
    func testPackingRoundTrips() {
        let style = TextStyle(traits: [.strong, .syntaxMark, .blockQuote], headingLevel: 3)
        XCTAssertEqual(TextStyle(packed: style.packed), style)
        XCTAssertEqual(TextStyle(packed: TextStyle.plain.packed), .plain)
    }

    func testClosingMarkEndsBold() {
        // After "**bold**", the character before is the closing mark.
        let mark = TextStyle(traits: [.strong, .syntaxMark])
        XCTAssertEqual(TypingStyle.style(after: mark, afterLineBreak: false), .plain)
    }

    func testInsideBoldStaysBold() {
        let bold = TextStyle(traits: [.strong])
        XCTAssertEqual(TypingStyle.style(after: bold, afterLineBreak: false), bold)
    }

    func testHeadingTextStaysHeadingButDropsMarks() {
        // "# |": the space after the hashes is part of the mark.
        let mark = TextStyle(traits: [.syntaxMark], headingLevel: 2)
        XCTAssertEqual(TypingStyle.style(after: mark, afterLineBreak: false), TextStyle(headingLevel: 2))
    }

    func testNewLineAfterHeadingIsPlain() {
        let heading = TextStyle(traits: [], headingLevel: 1)
        XCTAssertEqual(TypingStyle.style(after: heading, afterLineBreak: true), .plain)
    }

    func testNewLineInCodeBlockStaysCode() {
        let code = TextStyle(traits: [.codeBlock])
        XCTAssertEqual(TypingStyle.style(after: code, afterLineBreak: true), code)
    }

    func testAfterListMarkerIsPlain() {
        let marker = TextStyle(traits: [.listMarker])
        XCTAssertEqual(TypingStyle.style(after: marker, afterLineBreak: false), .plain)
    }

    func testQuoteCarriesOn() {
        let quote = TextStyle(traits: [.blockQuote, .emphasis, .syntaxMark])
        XCTAssertEqual(TypingStyle.style(after: quote, afterLineBreak: false), TextStyle(traits: [.blockQuote]))
    }

    func testStartOfTextIsPlain() {
        XCTAssertEqual(TypingStyle.style(after: nil, afterLineBreak: false), .plain)
    }
}
