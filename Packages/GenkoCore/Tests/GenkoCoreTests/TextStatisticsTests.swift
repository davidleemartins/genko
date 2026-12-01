import XCTest
@testable import GenkoCore

final class TextStatisticsTests: XCTestCase {
    func testEmpty() {
        XCTAssertEqual(TextStatistics.wordCount(""), 0)
    }

    func testPlainSentence() {
        XCTAssertEqual(TextStatistics.wordCount("The quick brown fox."), 4)
    }

    func testMarkdownMarksAreNotWords() {
        XCTAssertEqual(TextStatistics.wordCount("# Title\n\n- **bold** and *italic*\n> quote"), 5)
    }

    func testContractionsAndHyphens() {
        XCTAssertEqual(TextStatistics.wordCount("don't stop"), 2)
    }
}
