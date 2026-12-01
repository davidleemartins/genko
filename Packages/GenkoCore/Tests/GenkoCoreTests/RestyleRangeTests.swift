import XCTest
@testable import GenkoCore

final class RestyleRangeTests: XCTestCase {
    private func block(_ text: String, at needle: String) -> String {
        let ns = text as NSString
        let location = ns.range(of: needle).location
        let range = RestyleRange.blockRange(containing: NSRange(location: location, length: 0), in: ns)
        return ns.substring(with: range)
    }

    func testBlockIsBoundedByBlankLines() {
        let text = "one\n\ntwo a\ntwo b\n\nthree"
        XCTAssertEqual(block(text, at: "two b"), "two a\ntwo b\n\n")
    }

    func testFirstAndLastBlocks() {
        let text = "one\n\ntwo"
        XCTAssertEqual(block(text, at: "one"), "one\n\n")
        XCTAssertEqual(block(text, at: "two"), "two")
    }

    func testIndentedContinuationStaysWithListItem() {
        let text = "intro\n\n- item\n\n    continued\n\nafter"
        XCTAssertEqual(block(text, at: "continued"), "- item\n\n    continued\n\n")
    }

    func testEmptyText() {
        XCTAssertEqual(RestyleRange.blockRange(containing: NSRange(location: 0, length: 0), in: ""), NSRange(location: 0, length: 0))
    }

    func testCursorAtEndOfText() {
        let text = "a\n\nlast" as NSString
        let range = RestyleRange.blockRange(containing: NSRange(location: text.length, length: 0), in: text)
        XCTAssertEqual(text.substring(with: range), "last")
    }

    // MARK: Fences

    func testFenceRegions() {
        let text = "a\n```\ncode\n```\nb\n~~~\nmore\n" as NSString
        let regions = FencedCodeRegions.regions(in: text)
        XCTAssertEqual(regions.count, 2)
        XCTAssertEqual(text.substring(with: regions[0]), "```\ncode\n```\n")
        XCTAssertEqual(text.substring(with: regions[1]), "~~~\nmore\n")
    }

    func testFenceNeedsMatchingCharacterAndLength() {
        let text = "````\na\n```\nb\n````\n" as NSString
        let regions = FencedCodeRegions.regions(in: text)
        XCTAssertEqual(regions.count, 1)
        XCTAssertEqual(text.substring(with: regions[0]), text as String)
    }

    func testBacktickInInfoStringIsNotAFence() {
        let text = "``` a`b\nnot code\n" as NSString
        XCTAssertEqual(FencedCodeRegions.regions(in: text), [])
    }

    func testShiftedRegions() {
        let regions = [NSRange(location: 10, length: 5), NSRange(location: 20, length: 5)]
        let shifted = FencedCodeRegions.shifted(regions, after: 12, by: 3)
        XCTAssertEqual(shifted, [NSRange(location: 10, length: 8), NSRange(location: 23, length: 5)])
    }

    func testOpeningAFenceRestylesTheRestOfTheDocument() {
        let before = "intro\n\npara one\n\npara two\n\npara three\n" as NSString
        let after = "intro\n\n```\npara one\n\npara two\n\npara three\n" as NSString
        let edit = NSRange(location: 7, length: 4)
        let oldFences = FencedCodeRegions.shifted(FencedCodeRegions.regions(in: before), after: 7, by: 4)
        let newFences = FencedCodeRegions.regions(in: after)
        let range = RestyleRange.range(forEdit: edit, in: after, oldFences: oldFences, newFences: newFences)
        XCTAssertEqual(range.location, 7)
        XCTAssertEqual(NSMaxRange(range), after.length)
    }

    func testEditInsideFenceRestylesWholeFence() {
        let text = "a\n\n```\nline one\n\nline two\n```\n\nb\n" as NSString
        let fences = FencedCodeRegions.regions(in: text)
        let edit = text.range(of: "two")
        let range = RestyleRange.range(forEdit: edit, in: text, oldFences: fences, newFences: fences)
        let fence = fences[0]
        XCTAssertLessThanOrEqual(range.location, fence.location)
        XCTAssertGreaterThanOrEqual(NSMaxRange(range), NSMaxRange(fence))
        XCTAssertFalse(text.substring(with: range).contains("b\n"))
    }

    func testPlainEditOnlyRestylesItsBlock() {
        let text = "one\n\ntwo\n\nthree\n" as NSString
        let range = RestyleRange.range(forEdit: text.range(of: "two"), in: text, oldFences: [], newFences: [])
        XCTAssertEqual(text.substring(with: range), "two\n\n")
    }

    // MARK: Merging edits

    func testMergeWithNothingPendingIsTheEdit() {
        let merged = RestyleRange.merge(nil, withEdit: NSRange(location: 5, length: 1), changeInLength: 1, textLength: 20)
        XCTAssertEqual(merged, NSRange(location: 5, length: 1))
    }

    func testMergeShiftsPendingRangeAfterTheEdit() {
        // Pending 10..<12, then one character typed at 2.
        let merged = RestyleRange.merge(NSRange(location: 10, length: 2), withEdit: NSRange(location: 2, length: 1), changeInLength: 1, textLength: 30)
        XCTAssertEqual(merged, NSRange(location: 2, length: 11))
    }

    func testMergeKeepsPendingRangeBeforeTheEdit() {
        let merged = RestyleRange.merge(NSRange(location: 1, length: 2), withEdit: NSRange(location: 8, length: 0), changeInLength: -3, textLength: 30)
        XCTAssertEqual(merged, NSRange(location: 1, length: 7))
    }

    func testMergeGrowsWithTyping() {
        var pending: NSRange? = nil
        for offset in 4..<9 {
            pending = RestyleRange.merge(pending, withEdit: NSRange(location: offset, length: 1), changeInLength: 1, textLength: 20 + offset)
        }
        XCTAssertEqual(pending, NSRange(location: 4, length: 5))
    }

    func testMergeShrinksWhenPendingTextIsDeleted() {
        // Pending 4..<10, then 2..<12 deleted.
        let merged = RestyleRange.merge(NSRange(location: 4, length: 6), withEdit: NSRange(location: 2, length: 0), changeInLength: -10, textLength: 10)
        XCTAssertEqual(merged, NSRange(location: 2, length: 0))
    }

    func testMergeClampsToTextLength() {
        let merged = RestyleRange.merge(NSRange(location: 8, length: 4), withEdit: NSRange(location: 0, length: 0), changeInLength: -6, textLength: 5)
        XCTAssertEqual(merged, NSRange(location: 0, length: 5))
    }
}
