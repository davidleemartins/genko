import XCTest
@testable import GenkoCore

final class DraftModeTests: XCTestCase {
    func testTypingAtTheInsertionPointIsAllowed() {
        XCTAssertTrue(DraftMode.allows(replacing: "", with: "a"))
        XCTAssertTrue(DraftMode.allows(replacing: "", with: "a pasted paragraph\n"))
    }

    func testDeletingIsNotAllowed() {
        XCTAssertFalse(DraftMode.allows(replacing: "a", with: ""))
        XCTAssertFalse(DraftMode.allows(replacing: "a whole sentence.", with: ""))
    }

    func testTypingOverASelectionIsNotAllowed() {
        XCTAssertFalse(DraftMode.allows(replacing: "word", with: "x"))
        XCTAssertFalse(DraftMode.allows(replacing: "teh", with: "the"))
    }

    func testWrappingInMarksIsAllowed() {
        XCTAssertTrue(DraftMode.allows(replacing: "word", with: "**word**"))
        XCTAssertTrue(DraftMode.allows(replacing: "line", with: "# line"))
        XCTAssertTrue(DraftMode.allows(replacing: "one\ntwo", with: "- one\n- two"))
    }

    func testRemovingMarksIsNotAllowed() {
        XCTAssertFalse(DraftMode.allows(replacing: "**word**", with: "word"))
        XCTAssertFalse(DraftMode.allows(replacing: "## line", with: "# line"))
    }
}
