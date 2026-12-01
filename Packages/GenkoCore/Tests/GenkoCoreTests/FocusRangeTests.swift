import XCTest
@testable import GenkoCore

final class FocusRangeTests: XCTestCase {
    private let text = "First line\nsecond line.\n\nOne. Two here. Three.\n" as NSString

    private func substring(_ range: NSRange) -> String {
        text.substring(with: range)
    }

    func testParagraphCoversItsLines() {
        let range = FocusRange.paragraph(in: text, at: 3)
        XCTAssertEqual(substring(range), "First line\nsecond line.\n")
        XCTAssertEqual(FocusRange.paragraph(in: text, at: 15), range)
    }

    func testParagraphOnABlankLineIsThatLine() {
        let blank = text.range(of: "\n\n").location + 1
        XCTAssertEqual(substring(FocusRange.paragraph(in: text, at: blank)), "\n")
    }

    func testSentenceInTheMiddle() {
        let location = text.range(of: "here").location
        XCTAssertEqual(substring(FocusRange.sentence(in: text, at: location)), "Two here.")
    }

    func testSentenceAtTheEndOfTheText() {
        let range = FocusRange.sentence(in: text, at: text.length - 1)
        XCTAssertEqual(substring(range), "Three.")
    }

    func testSentenceInEmptyText() {
        XCTAssertEqual(FocusRange.sentence(in: "", at: 0), NSRange(location: 0, length: 0))
    }

    func testTypewriterOriginCentersTheCaret() {
        XCTAssertEqual(TypewriterScroll.originY(caretMidY: 1000, viewportHeight: 400, contentHeight: 3000), 800)
        XCTAssertEqual(TypewriterScroll.originY(caretMidY: 100, viewportHeight: 400, contentHeight: 3000), 0)
        XCTAssertEqual(TypewriterScroll.originY(caretMidY: 2950, viewportHeight: 400, contentHeight: 3000), 2600)
        XCTAssertEqual(TypewriterScroll.originY(caretMidY: 50, viewportHeight: 400, contentHeight: 200), 0)
    }

    func testSpanCoversBothRanges() {
        XCTAssertEqual(FocusRange.span(covering: NSRange(location: 10, length: 5), NSRange(location: 2, length: 3), length: 100),
                       NSRange(location: 2, length: 13))
        XCTAssertEqual(FocusRange.span(covering: NSRange(location: 90, length: 20), NSRange(location: 95, length: 1), length: 100),
                       NSRange(location: 90, length: 10))
    }
}
