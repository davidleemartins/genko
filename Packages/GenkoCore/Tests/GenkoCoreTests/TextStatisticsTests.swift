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

final class TextCountsTests: XCTestCase {
    func testEmptyTextCountsNothing() {
        XCTAssertEqual(TextStatistics.counts(""), .zero)
    }

    func testCountsAProseParagraph() {
        let counts = TextStatistics.counts("One fish. Two fish!\nRed fish?")
        XCTAssertEqual(counts.words, 6)
        XCTAssertEqual(counts.sentences, 3)
        XCTAssertEqual(counts.paragraphs, 1)
        XCTAssertEqual(counts.characters, 28)
        XCTAssertEqual(counts.charactersExcludingSpaces, 24)
        XCTAssertEqual(counts.readingMinutes, 1)
    }

    func testParagraphsAreSeparatedByBlankLines() {
        let text = "# Title\n\nFirst line\nsame paragraph.\n\n   \n---\n\nLast."
        XCTAssertEqual(TextStatistics.counts(text).paragraphs, 3)
    }

    func testReadingTimeRoundsUp() {
        XCTAssertEqual(TextStatistics.readingMinutes(words: 0), 0)
        XCTAssertEqual(TextStatistics.readingMinutes(words: 1), 1)
        XCTAssertEqual(TextStatistics.readingMinutes(words: 230), 1)
        XCTAssertEqual(TextStatistics.readingMinutes(words: 231), 2)
    }
}
