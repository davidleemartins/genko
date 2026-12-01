import Foundation
import Markdown

/// Works out how Markdown source should be styled while it's edited.
///
/// The styler parses text with swift-markdown and returns runs of ``TextStyle``
/// that cover the text with no gaps. The editor turns those styles into fonts and
/// colors. Syntax characters stay in the text and are marked so they can be dimmed.
public enum MarkdownStyler {
    /// Styles the whole of `text`.
    public static func runs(for text: String) -> [StyledRun] {
        runs(forChunk: text, at: 0)
    }

    /// Styles the part of `text` in `range`, which should start and end on block
    /// boundaries (see ``RestyleRange``). Run ranges are offsets into `text`.
    public static func runs(for text: NSString, in range: NSRange) -> [StyledRun] {
        runs(forChunk: text.substring(with: range), at: range.location)
    }

    static func runs(forChunk chunk: String, at baseOffset: Int) -> [StyledRun] {
        let offsets = SourceOffsets(chunk)
        guard offsets.utf16Length > 0 else { return [] }
        let source = chunk as NSString
        var collector = SpanCollector(source: source, offsets: offsets)
        let document = Document(parsing: chunk, options: [.disableSmartOpts])
        collector.visitChildren(of: document)
        return collector.spans.flattened(length: offsets.utf16Length, baseOffset: baseOffset)
    }
}

// MARK: - Spans

struct Span {
    var range: NSRange
    var traits: MarkdownTraits
    var headingLevel: Int
}

extension Array where Element == Span {
    /// Merges overlapping spans into contiguous runs covering `0..<length`.
    func flattened(length: Int, baseOffset: Int) -> [StyledRun] {
        guard length > 0 else { return [] }
        guard !isEmpty else {
            return [StyledRun(range: NSRange(location: baseOffset, length: length), style: .plain)]
        }

        // Events: (position, isStart, span index). Ends sort before starts at the same position.
        var events: [(position: Int, delta: Int, index: Int)] = []
        events.reserveCapacity(count * 2)
        for (index, span) in enumerated() where span.range.length > 0 {
            let start = Swift.max(0, span.range.location)
            let end = Swift.min(length, span.range.location + span.range.length)
            guard start < end else { continue }
            events.append((start, 1, index))
            events.append((end, -1, index))
        }
        events.sort { lhs, rhs in
            lhs.position != rhs.position ? lhs.position < rhs.position : lhs.delta < rhs.delta
        }

        var traitCounts = [Int](repeating: 0, count: MarkdownTraits.bitCount)
        var headingCounts = [Int](repeating: 0, count: 7)
        var runs: [StyledRun] = []
        var position = 0

        func currentStyle() -> TextStyle {
            var raw: UInt32 = 0
            for bit in 0..<MarkdownTraits.bitCount where traitCounts[bit] > 0 {
                raw |= 1 << UInt32(bit)
            }
            var level = 0
            for candidate in 1...6 where headingCounts[candidate] > 0 {
                level = candidate
                break
            }
            return TextStyle(traits: MarkdownTraits(rawValue: raw), headingLevel: level)
        }

        func emit(upTo end: Int) {
            guard end > position else { return }
            let style = currentStyle()
            if let last = runs.last, last.style == style,
               last.range.location + last.range.length == baseOffset + position {
                runs[runs.count - 1].range.length += end - position
            } else {
                runs.append(StyledRun(range: NSRange(location: baseOffset + position, length: end - position), style: style))
            }
            position = end
        }

        var eventIndex = 0
        while eventIndex < events.count {
            let eventPosition = events[eventIndex].position
            emit(upTo: eventPosition)
            while eventIndex < events.count && events[eventIndex].position == eventPosition {
                let event = events[eventIndex]
                let span = self[event.index]
                for bit in 0..<MarkdownTraits.bitCount where span.traits.rawValue & (1 << UInt32(bit)) != 0 {
                    traitCounts[bit] += event.delta
                }
                if span.headingLevel > 0 {
                    headingCounts[span.headingLevel] += event.delta
                }
                eventIndex += 1
            }
        }
        emit(upTo: length)
        return runs
    }
}

// MARK: - Collecting spans from the syntax tree

struct SpanCollector {
    let source: NSString
    let offsets: SourceOffsets
    var spans: [Span] = []

    init(source: NSString, offsets: SourceOffsets) {
        self.source = source
        self.offsets = offsets
    }

    // MARK: Helpers

    private func nsRange(_ range: SourceRange?) -> NSRange? {
        guard let range else { return nil }
        let start = offsets.offset(line: range.lowerBound.line, column: range.lowerBound.column)
        let end = offsets.offset(line: range.upperBound.line, column: range.upperBound.column)
        guard end >= start else { return nil }
        return NSRange(location: start, length: end - start)
    }

    private mutating func add(_ range: NSRange, _ traits: MarkdownTraits, heading: Int = 0) {
        guard range.length > 0 else { return }
        spans.append(Span(range: range, traits: traits, headingLevel: heading))
    }

    private func character(at offset: Int) -> unichar? {
        guard offset >= 0 && offset < source.length else { return nil }
        return source.character(at: offset)
    }

    /// Counts how many times `character` repeats starting at `offset`.
    private func runLength(of character: unichar, from offset: Int, limit: Int) -> Int {
        var count = 0
        while offset + count < limit, self.character(at: offset + count) == character {
            count += 1
        }
        return count
    }

    /// Counts how many times `character` repeats going backwards from just before `end`.
    private func runLength(of character: unichar, endingAt end: Int, limit: Int) -> Int {
        var count = 0
        while end - count - 1 >= limit, self.character(at: end - count - 1) == character {
            count += 1
        }
        return count
    }

    /// Ranges of the lines (without line endings) covered by `range`.
    private func lineRanges(in range: NSRange) -> [NSRange] {
        var result: [NSRange] = []
        var location = range.location
        let end = range.location + range.length
        while location < end {
            var lineEnd = 0
            var contentsEnd = 0
            source.getLineStart(nil, end: &lineEnd, contentsEnd: &contentsEnd, for: NSRange(location: location, length: 0))
            let contentEnd = min(contentsEnd, end)
            result.append(NSRange(location: location, length: max(0, contentEnd - location)))
            if lineEnd <= location { break }
            location = lineEnd
        }
        return result
    }

    private func skipSpaces(from offset: Int, limit: Int, max maximum: Int = .max) -> Int {
        var position = offset
        var skipped = 0
        while position < limit, skipped < maximum, let c = character(at: position), c == 0x20 || c == 0x09 {
            position += 1
            skipped += 1
        }
        return position
    }

    // MARK: Walking

    mutating func visitChildren(of markup: Markup) {
        for child in markup.children {
            visit(child)
        }
    }

    mutating func visit(_ markup: Markup) {
        guard let range = nsRange(markup.range) else {
            visitChildren(of: markup)
            return
        }

        switch markup {
        case let heading as Heading:
            styleHeading(heading, range: range)
        case is Emphasis:
            styleDelimited(range: range, traits: .emphasis, markers: [0x2A, 0x5F])
        case is Strong:
            styleDelimited(range: range, traits: .strong, markers: [0x2A, 0x5F])
        case is Strikethrough:
            styleDelimited(range: range, traits: .strikethrough, markers: [0x7E])
        case is InlineCode:
            styleInlineCode(range: range)
        case let link as Link:
            styleLink(link, range: range, isImage: false)
        case let image as Image:
            styleLink(image, range: range, isImage: true)
        case is BlockQuote:
            styleBlockQuote(range: range)
        case let item as ListItem:
            styleListItem(item, range: range)
        case let code as CodeBlock:
            styleCodeBlock(code, range: range)
            return
        case is ThematicBreak:
            add(range, [.thematicBreak, .syntaxMark])
        case is HTMLBlock, is InlineHTML:
            add(range, [.html, .syntaxMark])
        case is Table:
            styleTable(range: range)
        case let text as Text:
            styleBareLinks(in: text, range: range)
        default:
            break
        }
        visitChildren(of: markup)
    }

    // MARK: Element styles

    private mutating func styleHeading(_ heading: Heading, range: NSRange) {
        let level = min(max(heading.level, 1), 6)
        // cmark's heading range can stop before a closing "#" sequence, so work
        // from the whole lines the heading sits on.
        let lines = lineRanges(in: source.lineRange(for: range))
        guard let first = lines.first, let last = lines.last else { return }
        let fullRange = NSRange(location: first.location, length: NSMaxRange(last) - first.location)
        add(NSUnionRange(range, fullRange), [], heading: level)

        let firstEnd = NSMaxRange(first)
        let start = skipSpaces(from: first.location, limit: firstEnd, max: 3)
        let hashes = runLength(of: 0x23, from: start, limit: firstEnd)
        if hashes > 0 && lines.count == 1 {
            // ATX heading: leading #s plus the space after them, and any closing #s.
            let afterHashes = skipSpaces(from: start + hashes, limit: firstEnd)
            add(NSRange(location: start, length: afterHashes - start), .syntaxMark)
            var contentEnd = firstEnd
            while contentEnd > afterHashes, let c = character(at: contentEnd - 1), c == 0x20 || c == 0x09 {
                contentEnd -= 1
            }
            let closing = runLength(of: 0x23, endingAt: contentEnd, limit: afterHashes)
            if closing > 0 {
                let closingStart = contentEnd - closing
                let precededBySpace = closingStart == afterHashes || character(at: closingStart - 1) == 0x20 || character(at: closingStart - 1) == 0x09
                if precededBySpace {
                    add(NSRange(location: closingStart, length: firstEnd - closingStart), .syntaxMark)
                }
            }
        } else if lines.count > 1 {
            // Setext heading: the === or --- line.
            add(last, .syntaxMark)
        }
    }

    private mutating func styleDelimited(range: NSRange, traits: MarkdownTraits, markers: Set<unichar>) {
        add(range, traits)
        guard let first = character(at: range.location), markers.contains(first) else { return }
        let end = range.location + range.length
        // Mark the whole run of delimiters, so nested emphasis such as ***both***
        // is dimmed however cmark splits the run between the nodes.
        let opening = runLength(of: first, from: range.location, limit: end)
        guard opening < range.length else { return }
        let closing = runLength(of: first, endingAt: end, limit: range.location + opening)
        add(NSRange(location: range.location, length: opening), .syntaxMark)
        add(NSRange(location: end - closing, length: closing), .syntaxMark)
    }

    private mutating func styleInlineCode(range: NSRange) {
        add(range, .inlineCode)
        let end = range.location + range.length
        let ticks = runLength(of: 0x60, from: range.location, limit: end)
        guard ticks > 0, ticks * 2 <= range.length else { return }
        add(NSRange(location: range.location, length: ticks), .syntaxMark)
        add(NSRange(location: end - ticks, length: ticks), .syntaxMark)
    }

    private mutating func styleLink(_ markup: Markup, range: NSRange, isImage: Bool) {
        add(range, .link)
        let end = range.location + range.length
        let opener: unichar = isImage ? 0x21 : 0x5B // "!" or "["
        guard let first = character(at: range.location) else { return }

        if first == 0x3C, character(at: end - 1) == 0x3E {
            // Autolink: <https://example.com>
            add(NSRange(location: range.location, length: 1), .syntaxMark)
            add(NSRange(location: end - 1, length: 1), .syntaxMark)
            return
        }
        guard first == opener else { return }

        let openLength = isImage ? 2 : 1 // "![" or "["
        add(NSRange(location: range.location, length: openLength), .syntaxMark)

        // The label ends at the "]" that closes it. Find it after the last child's text.
        var labelEnd = range.location + openLength
        for child in markup.children {
            if let childRange = nsRange(child.range) {
                labelEnd = max(labelEnd, childRange.location + childRange.length)
            }
        }
        // Step over any characters the children don't cover (such as escapes) up to "]".
        while labelEnd < end, character(at: labelEnd) != 0x5D {
            labelEnd += 1
        }
        guard labelEnd < end else { return }
        // "]" plus the destination "(url)" or reference "[ref]".
        let tail = NSRange(location: labelEnd, length: end - labelEnd)
        add(tail, .syntaxMark)
        if tail.length > 1 {
            add(NSRange(location: labelEnd + 1, length: tail.length - 1), .linkDestination)
        }
    }

    private mutating func styleBlockQuote(range: NSRange) {
        add(range, .blockQuote)
        for line in lineRanges(in: range) {
            let lineEnd = line.location + line.length
            var position = skipSpaces(from: line.location, limit: lineEnd, max: 3)
            // Nested quotes repeat the marker: "> > text".
            while position < lineEnd, character(at: position) == 0x3E {
                let markerStart = position
                position += 1
                if position < lineEnd, character(at: position) == 0x20 {
                    position += 1
                }
                add(NSRange(location: markerStart, length: position - markerStart), .syntaxMark)
                position = skipSpaces(from: position, limit: lineEnd, max: 3)
            }
        }
    }

    private mutating func styleListItem(_ item: ListItem, range: NSRange) {
        let lineEnd: Int = {
            var contentsEnd = 0
            source.getLineStart(nil, end: nil, contentsEnd: &contentsEnd, for: NSRange(location: range.location, length: 0))
            return contentsEnd
        }()
        let start = skipSpaces(from: range.location, limit: lineEnd)
        var position = start
        if let c = character(at: position), c == 0x2D || c == 0x2A || c == 0x2B {
            position += 1
        } else {
            while position < lineEnd, let c = character(at: position), c >= 0x30 && c <= 0x39 {
                position += 1
            }
            guard position > start, position - start <= 9,
                  let c = character(at: position), c == 0x2E || c == 0x29 else { return }
            position += 1
        }
        add(NSRange(location: start, length: position - start), .listMarker)

        if item.checkbox != nil {
            let boxStart = skipSpaces(from: position, limit: lineEnd)
            if boxStart + 3 <= lineEnd, character(at: boxStart) == 0x5B, character(at: boxStart + 2) == 0x5D {
                add(NSRange(location: boxStart, length: 3), .listMarker)
            }
        }
    }

    private mutating func styleCodeBlock(_ code: CodeBlock, range: NSRange) {
        add(range, .codeBlock)
        let lines = lineRanges(in: range)
        guard let first = lines.first else { return }
        let firstEnd = first.location + first.length
        let fenceStart = skipSpaces(from: first.location, limit: firstEnd, max: 3)
        guard let fenceCharacter = character(at: fenceStart), fenceCharacter == 0x60 || fenceCharacter == 0x7E else {
            return // Indented code block: no fences to dim.
        }
        let fenceLength = runLength(of: fenceCharacter, from: fenceStart, limit: firstEnd)
        guard fenceLength >= 3 else { return }
        add(first, .syntaxMark)
        if lines.count > 1, let last = lines.last {
            let lastEnd = last.location + last.length
            let closeStart = skipSpaces(from: last.location, limit: lastEnd, max: 3)
            let closeLength = runLength(of: fenceCharacter, from: closeStart, limit: lastEnd)
            if closeLength >= fenceLength, skipSpaces(from: closeStart + closeLength, limit: lastEnd) == lastEnd {
                add(last, .syntaxMark)
            }
        }
    }

    private mutating func styleTable(range: NSRange) {
        add(range, .table)
        let lines = lineRanges(in: range)
        for (index, line) in lines.enumerated() {
            if index == 1 {
                // The delimiter row: |---|:---:|
                add(line, .syntaxMark)
                continue
            }
            let lineEnd = line.location + line.length
            var position = line.location
            while position < lineEnd {
                let c = character(at: position)
                if c == 0x5C { // backslash escapes the next character
                    position += 2
                    continue
                }
                if c == 0x7C {
                    add(NSRange(location: position, length: 1), .syntaxMark)
                }
                position += 1
            }
        }
    }

    /// GitHub-flavored bare links ("https://…", "www.…") aren't parsed by
    /// swift-markdown, so find them in plain text runs.
    private mutating func styleBareLinks(in text: Text, range: NSRange) {
        guard range.length >= 4 else { return }
        let string = text.string
        guard string.contains("http") || string.contains("www.") else { return }
        let substring = source.substring(with: range)
        let nsSubstring = substring as NSString
        for match in Self.bareLinkExpression.matches(in: substring, range: NSRange(location: 0, length: nsSubstring.length)) {
            var matchRange = match.range
            // Trailing punctuation isn't part of the link.
            while matchRange.length > 0,
                  let last = Unicode.Scalar(nsSubstring.character(at: matchRange.location + matchRange.length - 1)),
                  ".,:;!?)'\"".unicodeScalars.contains(last) {
                matchRange.length -= 1
            }
            add(NSRange(location: range.location + matchRange.location, length: matchRange.length), .link)
        }
    }

    nonisolated(unsafe) private static let bareLinkExpression: NSRegularExpression = {
        // swiftlint:disable:next force_try
        try! NSRegularExpression(pattern: #"(?:https?://|www\.)[^\s<>]+"#, options: [.caseInsensitive])
    }()
}
