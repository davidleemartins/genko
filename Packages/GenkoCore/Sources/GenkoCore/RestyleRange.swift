import Foundation

/// Decides how much text to restyle after an edit.
///
/// Markdown is styled one block at a time. After an edit, the editor restyles
/// the blocks the edit touched, expanded so the parser sees whole constructs:
/// - a block ends at a blank line followed by an unindented line, so indented
///   list continuations stay with their list item;
/// - fenced code blocks are restyled whole, and when an edit opens or closes a
///   fence, everything whose code-block state changed is restyled too.
public enum RestyleRange {
    /// The range to restyle after an edit.
    ///
    /// - Parameters:
    ///   - edited: the edited range in the new text.
    ///   - text: the text after the edit.
    ///   - oldFences: fenced code regions before the edit, already shifted to
    ///     new-text offsets with ``FencedCodeRegions/shifted(_:after:by:)``.
    ///   - newFences: fenced code regions in the new text.
    public static func range(
        forEdit edited: NSRange,
        in text: NSString,
        oldFences: [NSRange],
        newFences: [NSRange]
    ) -> NSRange {
        var range = clamp(edited, to: text.length)
        if let changed = FencedCodeRegions.changedRange(old: oldFences, new: newFences) {
            range = NSUnionRange(range, clamp(changed, to: text.length))
        }
        // Expanding to block boundaries can pull in a fence, which then has to be
        // covered whole, which can reach further blocks. Repeat until it settles.
        for _ in 0..<8 {
            var expanded = blockRange(containing: range, in: text)
            for fence in newFences where NSIntersectionRange(fence, expanded).length > 0
                || NSLocationInRange(expanded.location, fence) {
                expanded = NSUnionRange(expanded, fence)
            }
            if expanded == range { break }
            range = expanded
        }
        return range
    }

    /// Expands `range` to whole blocks.
    public static func blockRange(containing range: NSRange, in text: NSString) -> NSRange {
        let length = text.length
        guard length > 0 else { return NSRange(location: 0, length: 0) }
        let clamped = clamp(range, to: length)

        // Start: walk back line by line until a line that starts a block:
        // an unindented, non-blank line that follows a blank line (or the start).
        var start = text.lineRange(for: NSRange(location: clamped.location, length: 0)).location
        while start > 0 {
            let previous = text.lineRange(for: NSRange(location: start - 1, length: 0))
            if isBlank(previous, in: text) && !isIndentedOrBlank(lineAt: start, in: text) {
                break
            }
            start = previous.location
        }

        // End: walk forward until a blank line that's followed by an unindented line (or the end).
        let endAnchor = max(clamped.location, NSMaxRange(clamped) - 1)
        var lastLine = text.lineRange(for: NSRange(location: min(endAnchor, length - 1), length: 0))
        var end = NSMaxRange(lastLine)
        while end < length {
            if isBlank(lastLine, in: text) && !isIndentedOrBlank(lineAt: end, in: text) {
                break
            }
            lastLine = text.lineRange(for: NSRange(location: end, length: 0))
            end = NSMaxRange(lastLine)
        }
        return NSRange(location: start, length: end - start)
    }

    static func clamp(_ range: NSRange, to length: Int) -> NSRange {
        let location = min(max(range.location, 0), length)
        let end = min(max(NSMaxRange(range), location), length)
        return NSRange(location: location, length: end - location)
    }

    static func isBlank(_ line: NSRange, in text: NSString) -> Bool {
        var index = line.location
        let end = NSMaxRange(line)
        while index < end {
            switch text.character(at: index) {
            case 0x20, 0x09, 0x0A, 0x0D:
                index += 1
            default:
                return false
            }
        }
        return true
    }

    static func isIndentedOrBlank(lineAt location: Int, in text: NSString) -> Bool {
        guard location < text.length else { return true }
        let line = text.lineRange(for: NSRange(location: location, length: 0))
        if isBlank(line, in: text) { return true }
        let first = text.character(at: line.location)
        return first == 0x20 || first == 0x09
    }

    /// Folds a new edit into a range that is already waiting to be re-styled.
    ///
    /// - Parameters:
    ///   - pending: the waiting range, in offsets from before this edit.
    ///   - edited: the edited range, in offsets after the edit.
    ///   - delta: how much the edit changed the text's length.
    ///   - textLength: the text's length after the edit.
    /// - Returns: a range in offsets after the edit that covers both.
    public static func merge(_ pending: NSRange?, withEdit edited: NSRange, changeInLength delta: Int, textLength: Int) -> NSRange {
        let edit = clamp(edited, to: textLength)
        guard let pending else { return edit }
        // The edit replaced old[edited.location ..< oldEditEnd].
        let oldEditEnd = NSMaxRange(edited) - delta
        func map(_ offset: Int) -> Int {
            if offset >= oldEditEnd { return offset + delta }
            if offset > edited.location { return NSMaxRange(edited) }
            return offset
        }
        let start = map(pending.location)
        let end = max(start, map(NSMaxRange(pending)))
        let mapped = clamp(NSRange(location: start, length: end - start), to: textLength)
        return NSUnionRange(mapped, edit)
    }
}

/// Finds fenced code blocks (``` or ~~~) with a fast line scan.
public enum FencedCodeRegions {
    /// The ranges of fenced code blocks in `text`, each from the start of its
    /// opening fence line to the end of its closing fence line (or the end of
    /// the text when the fence is never closed).
    public static func regions(in text: NSString) -> [NSRange] {
        let length = text.length
        guard length > 0 else { return [] }
        var buffer = [unichar](repeating: 0, count: length)
        text.getCharacters(&buffer, range: NSRange(location: 0, length: length))

        var regions: [NSRange] = []
        var open: (start: Int, character: unichar, count: Int)?
        var lineStart = 0
        while lineStart < length {
            var lineEnd = lineStart
            while lineEnd < length && buffer[lineEnd] != 0x0A && buffer[lineEnd] != 0x0D {
                lineEnd += 1
            }
            var next = lineEnd
            if next < length && buffer[next] == 0x0D { next += 1 }
            if next < length && buffer[next] == 0x0A { next += 1 }

            // Up to three spaces of indentation, then a run of ` or ~.
            var position = lineStart
            var spaces = 0
            while position < lineEnd && buffer[position] == 0x20 && spaces < 3 {
                position += 1
                spaces += 1
            }
            if position < lineEnd, buffer[position] == 0x60 || buffer[position] == 0x7E {
                let character = buffer[position]
                var count = 0
                while position + count < lineEnd && buffer[position + count] == character {
                    count += 1
                }
                if count >= 3 {
                    let rest = (position + count)..<lineEnd
                    if let current = open {
                        let onlySpacesAfter = rest.allSatisfy { buffer[$0] == 0x20 || buffer[$0] == 0x09 }
                        if character == current.character && count >= current.count && onlySpacesAfter {
                            regions.append(NSRange(location: current.start, length: next - current.start))
                            open = nil
                        }
                    } else {
                        // A backtick fence's info string can't contain backticks.
                        let validInfo = character == 0x7E || !rest.contains { buffer[$0] == 0x60 }
                        if validInfo {
                            open = (lineStart, character, count)
                        }
                    }
                }
            }
            lineStart = next
        }
        if let current = open {
            regions.append(NSRange(location: current.start, length: length - current.start))
        }
        return regions
    }

    /// Moves regions to account for an edit: regions at or after `location`
    /// shift by `delta`. A region the edit lands inside grows or shrinks.
    public static func shifted(_ regions: [NSRange], after location: Int, by delta: Int) -> [NSRange] {
        guard delta != 0 else { return regions }
        return regions.map { region in
            if region.location >= location {
                return NSRange(location: max(0, region.location + delta), length: region.length)
            } else if NSMaxRange(region) > location {
                return NSRange(location: region.location, length: max(0, region.length + delta))
            } else {
                return region
            }
        }
    }

    /// The smallest range covering every region that differs between `old` and `new`.
    public static func changedRange(old: [NSRange], new: [NSRange]) -> NSRange? {
        let oldSet = Set(old.map { RangeKey($0) })
        let newSet = Set(new.map { RangeKey($0) })
        let changed = oldSet.symmetricDifference(newSet)
        guard let first = changed.first else { return nil }
        return changed.dropFirst().reduce(first.range) { NSUnionRange($0, $1.range) }
    }

    private struct RangeKey: Hashable {
        let location: Int
        let length: Int
        init(_ range: NSRange) {
            location = range.location
            length = range.length
        }
        var range: NSRange { NSRange(location: location, length: length) }
    }
}
