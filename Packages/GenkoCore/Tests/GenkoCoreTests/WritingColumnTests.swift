import XCTest
@testable import GenkoCore

final class WritingColumnTests: XCTestCase {
    func testCentersColumnInWideView() {
        // 72 characters at 8pt = 576pt column; (1000 - 576) / 2 = 212.
        XCTAssertEqual(WritingColumn.horizontalInset(viewWidth: 1000, averageCharacterWidth: 8), 212)
    }

    func testNarrowViewKeepsMinimumMargin() {
        XCTAssertEqual(WritingColumn.horizontalInset(viewWidth: 400, averageCharacterWidth: 8), WritingColumn.minimumMargin)
    }

    func testSettingsLineWidthChangesTheColumn() {
        // 100 characters at 8pt = 800pt column; (1000 - 800) / 2 = 100.
        XCTAssertEqual(WritingColumn.horizontalInset(viewWidth: 1000, averageCharacterWidth: 8, characters: 100), 100)
        // 50 characters at 8pt = 400pt column; (1000 - 400) / 2 = 300.
        XCTAssertEqual(WritingColumn.horizontalInset(viewWidth: 1000, averageCharacterWidth: 8, characters: 50), 300)
    }

    func testLineWidthIsKeptInRange() {
        XCTAssertEqual(
            WritingColumn.horizontalInset(viewWidth: 1000, averageCharacterWidth: 8, characters: 500),
            WritingColumn.horizontalInset(viewWidth: 1000, averageCharacterWidth: 8, characters: 100))
        XCTAssertEqual(
            WritingColumn.horizontalInset(viewWidth: 1000, averageCharacterWidth: 8, characters: 1),
            WritingColumn.horizontalInset(viewWidth: 1000, averageCharacterWidth: 8, characters: 50))
    }
}
