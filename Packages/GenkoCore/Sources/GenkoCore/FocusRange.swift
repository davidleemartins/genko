import Foundation

/// What focus mode keeps undimmed around the insertion point.
public enum FocusUnit: String, CaseIterable, Identifiable, Sendable {
    case sentence
    case paragraph

    public var id: String { rawValue }
}

/// Finds the sentence or paragraph around a location, for focus mode.
public enum FocusRange {
    public static func range(_ unit: FocusUnit, in text: NSString, at location: Int) -> NSRange {
        switch unit {
        case .sentence: return sentence(in: text, at: location)
        case .paragraph: return paragraph(in: text, at: location)
        }
    }

    /// The run of non-blank lines around `location`, including their line breaks.
    /// On a blank line it's that line alone.
    public static func paragraph(in text: NSString, at location: Int) -> NSRange {
        let location = min(max(location, 0), text.length)
        let line = text.lineRange(for: NSRange(location: location, length: 0))
        if isBlank(line, in: text) { return line }

        var start = line.location
        while start > 0 {
            let previous = text.lineRange(for: NSRange(location: start - 1, length: 0))
            if isBlank(previous, in: text) { break }
            start = previous.location
        }
        var end = NSMaxRange(line)
        while end < text.length {
            let next = text.lineRange(for: NSRange(location: end, length: 0))
            if isBlank(next, in: text) { break }
            end = NSMaxRange(next)
        }
        return NSRange(location: start, length: end - start)
    }

    /// The sentence around `location`, within its paragraph. Between sentences it's
    /// the one before. With no sentence found it's the paragraph.
    public static func sentence(in text: NSString, at location: Int) -> NSRange {
        let location = min(max(location, 0), text.length)
        let paragraphRange = paragraph(in: text, at: location)
        guard paragraphRange.length > 0 else { return paragraphRange }

        var found: NSRange?
        var last: NSRange?
        text.enumerateSubstrings(in: paragraphRange, options: [.bySentences, .substringNotRequired]) { _, range, enclosing, stop in
            last = range
            if location >= enclosing.location && location < NSMaxRange(enclosing) {
                found = range
                stop.pointee = true
            }
        }
        return trimmingTrailingWhitespace(found ?? last ?? paragraphRange, in: text)
    }

    /// The system's sentence ranges include the spaces and line break after them.
    private static func trimmingTrailingWhitespace(_ range: NSRange, in text: NSString) -> NSRange {
        var end = NSMaxRange(range)
        while end > range.location,
              let scalar = Unicode.Scalar(text.character(at: end - 1)),
              CharacterSet.whitespacesAndNewlines.contains(scalar) {
            end -= 1
        }
        return NSRange(location: range.location, length: end - range.location)
    }

    private static func isBlank(_ line: NSRange, in text: NSString) -> Bool {
        text.substring(with: line).allSatisfy(\.isWhitespace)
    }
}

/// Where to scroll so the insertion point stays near the middle of the editor.
extension FocusRange {
    /// The smallest range covering both `a` and `b`, kept within `length`.
    public static func span(covering a: NSRange, _ b: NSRange, length: Int) -> NSRange {
        let start = max(0, min(a.location, b.location))
        let end = min(length, max(NSMaxRange(a), NSMaxRange(b)))
        return NSRange(location: start, length: max(0, end - start))
    }
}

public enum TypewriterScroll {
    /// The scroll position (the visible area's top) that puts `caretMidY` at the
    /// viewport's center, kept within the content.
    public static func originY(caretMidY: Double, viewportHeight: Double, contentHeight: Double) -> Double {
        let maximum = max(contentHeight - viewportHeight, 0)
        return min(max(caretMidY - viewportHeight / 2, 0), maximum)
    }
}
