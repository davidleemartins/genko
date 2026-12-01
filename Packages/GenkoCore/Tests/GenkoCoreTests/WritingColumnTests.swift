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
}
