import Foundation

/// Keeps TeX math away from the Markdown parser.
///
/// Markdown would read `$a_1 * b_2$` as emphasis, so before parsing, each math
/// span is swapped for a placeholder made of letters and digits, which Markdown
/// leaves alone. After rendering, ``restore(in:spans:)`` puts the math back as
/// `<span class="math">` elements for KaTeX.
///
/// A placeholder keeps the same number of line breaks as the math it replaces,
/// so cmark's source positions still line up with the editor's lines.
public enum MathSpans {
    public struct Span: Equatable, Sendable {
        public var tex: String
        public var isDisplay: Bool

        public init(tex: String, isDisplay: Bool) {
            self.tex = tex
            self.isDisplay = isDisplay
        }
    }

    static let prefix = "GENKOMATHq"
    static let continuation = "GENKOMATHqcZ"

    /// Returns `markdown` with math replaced by placeholders, and the math found.
    public static func protect(_ markdown: String) -> (text: String, spans: [Span]) {
        guard markdown.contains("$") else { return (markdown, []) }
        let chars = Array(markdown.unicodeScalars)
        let count = chars.count
        var output = String.UnicodeScalarView()
        var spans: [Span] = []
        var index = 0
        var lineStart = true
        var fence: (char: Unicode.Scalar, length: Int)? = nil
        var previousLineBlank = true
        var inIndentedCode = false

        func lineEnd(from start: Int) -> Int {
            var end = start
            while end < count && chars[end] != "\n" { end += 1 }
            return end
        }

        func copyLine(from start: Int) -> Int {
            let end = lineEnd(from: start)
            let stop = min(end + 1, count)
            output.append(contentsOf: chars[start..<stop])
            return stop
        }

        func isBlank(_ start: Int, _ end: Int) -> Bool {
            chars[start..<end].allSatisfy { $0 == " " || $0 == "\t" || $0 == "\r" }
        }

        /// Whether a blank line starts right after the newline at `newline`.
        func blankLineFollows(_ newline: Int) -> Bool {
            var probe = newline + 1
            while probe < count && (chars[probe] == " " || chars[probe] == "\t" || chars[probe] == "\r") { probe += 1 }
            return probe >= count || chars[probe] == "\n"
        }

        func placeholder(for start: Int, _ end: Int, tex: String, display: Bool) {
            output.append(contentsOf: "\(prefix)\(spans.count)Z".unicodeScalars)
            for scalar in chars[start..<end] where scalar == "\n" {
                output.append("\n")
                output.append(contentsOf: continuation.unicodeScalars)
            }
            spans.append(Span(tex: tex, isDisplay: display))
        }

        while index < count {
            if lineStart {
                lineStart = false
                let end = lineEnd(from: index)
                let blank = isBlank(index, end)

                // Fenced code is copied as is.
                if let open = fence {
                    if fenceLength(chars, from: index, to: end, char: open.char).map({ $0 >= open.length }) == true,
                       chars[index..<end].allSatisfy({ $0 == open.char || $0 == " " || $0 == "\t" || $0 == "\r" }) {
                        fence = nil
                    }
                    index = copyLine(from: index)
                    lineStart = true
                    previousLineBlank = false
                    continue
                }
                if let opening = openingFence(chars, from: index, to: end) {
                    fence = opening
                    index = copyLine(from: index)
                    lineStart = true
                    previousLineBlank = false
                    continue
                }

                // Indented code is copied as is.
                if !blank && (previousLineBlank || inIndentedCode) && isIndentedCode(chars, from: index, to: end) {
                    inIndentedCode = true
                    index = copyLine(from: index)
                    lineStart = true
                    previousLineBlank = false
                    continue
                }
                if !blank { inIndentedCode = false }
                previousLineBlank = blank
            }

            let scalar = chars[index]
            switch scalar {
            case "\n":
                output.append(scalar)
                index += 1
                lineStart = true

            case "\\":
                // An escaped character, such as \$, stays as it is.
                output.append(scalar)
                if index + 1 < count && chars[index + 1] != "\n" {
                    output.append(chars[index + 1])
                    index += 2
                } else {
                    index += 1
                }

            case "`":
                var run = index
                while run < count && chars[run] == "`" { run += 1 }
                let length = run - index
                if let close = closingBackticks(chars, from: run, length: length, blankLineFollows: blankLineFollows) {
                    output.append(contentsOf: chars[index..<close])
                    index = close
                } else {
                    output.append(contentsOf: chars[index..<run])
                    index = run
                }

            case "$":
                if index + 1 < count && chars[index + 1] == "$" {
                    if let close = closingDisplay(chars, from: index + 2, blankLineFollows: blankLineFollows) {
                        let tex = String(String.UnicodeScalarView(chars[(index + 2)..<close]))
                        if !tex.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty {
                            placeholder(for: index, close + 2, tex: tex.trimmingCharacters(in: .whitespacesAndNewlines), display: true)
                            index = close + 2
                            break
                        }
                    }
                    output.append(contentsOf: chars[index..<(index + 2)])
                    index += 2
                } else if let close = closingInline(chars, from: index + 1, blankLineFollows: blankLineFollows) {
                    let tex = String(String.UnicodeScalarView(chars[(index + 1)..<close]))
                    placeholder(for: index, close + 1, tex: tex, display: false)
                    index = close + 1
                } else {
                    output.append(scalar)
                    index += 1
                }

            default:
                output.append(scalar)
                index += 1
            }
        }
        return (String(output), spans)
    }

    /// Puts the math back into rendered HTML.
    public static func restore(in html: String, spans: [Span]) -> String {
        guard !spans.isEmpty else { return html }
        let pattern = "\(prefix)([0-9]+)Z(?:\\s*\(continuation))*"
        guard let expression = try? NSRegularExpression(pattern: pattern) else { return html }
        let source = html as NSString
        var result = ""
        var last = 0
        for match in expression.matches(in: html, range: NSRange(location: 0, length: source.length)) {
            result += source.substring(with: NSRange(location: last, length: match.range.location - last))
            let number = Int(source.substring(with: match.range(at: 1))) ?? -1
            if spans.indices.contains(number) {
                let span = spans[number]
                let kind = span.isDisplay ? "math math-display" : "math math-inline"
                result += "<span class=\"\(kind)\">\(escapeHTML(span.tex))</span>"
            } else {
                result += source.substring(with: match.range)
            }
            last = NSMaxRange(match.range)
        }
        result += source.substring(from: last)
        return result
    }

    static func escapeHTML(_ text: String) -> String {
        var escaped = ""
        escaped.reserveCapacity(text.count)
        for character in text {
            switch character {
            case "&": escaped += "&amp;"
            case "<": escaped += "&lt;"
            case ">": escaped += "&gt;"
            case "\"": escaped += "&quot;"
            default: escaped.append(character)
            }
        }
        return escaped
    }

    // MARK: Scanning helpers

    private static func leadingSpaces(_ chars: [Unicode.Scalar], from start: Int, to end: Int) -> Int {
        var index = start
        while index < end && chars[index] == " " { index += 1 }
        return index - start
    }

    private static func fenceLength(_ chars: [Unicode.Scalar], from start: Int, to end: Int, char: Unicode.Scalar) -> Int? {
        let indent = leadingSpaces(chars, from: start, to: end)
        guard indent <= 3 else { return nil }
        var index = start + indent
        while index < end && chars[index] == char { index += 1 }
        let length = index - start - indent
        return length >= 3 ? length : nil
    }

    private static func openingFence(_ chars: [Unicode.Scalar], from start: Int, to end: Int) -> (char: Unicode.Scalar, length: Int)? {
        let indent = leadingSpaces(chars, from: start, to: end)
        guard indent <= 3, start + indent < end else { return nil }
        let char = chars[start + indent]
        guard char == "`" || char == "~", let length = fenceLength(chars, from: start, to: end, char: char) else { return nil }
        if char == "`" {
            // A backtick fence's info string can't contain a backtick.
            let info = chars[(start + indent + length)..<end]
            if info.contains("`") { return nil }
        }
        return (char, length)
    }

    private static func isIndentedCode(_ chars: [Unicode.Scalar], from start: Int, to end: Int) -> Bool {
        if start < end && chars[start] == "\t" { return true }
        return leadingSpaces(chars, from: start, to: end) >= 4
    }

    private static func closingBackticks(_ chars: [Unicode.Scalar], from start: Int, length: Int, blankLineFollows: (Int) -> Bool) -> Int? {
        var index = start
        while index < chars.count {
            let scalar = chars[index]
            if scalar == "\n" && blankLineFollows(index) { return nil }
            if scalar == "`" {
                var run = index
                while run < chars.count && chars[run] == "`" { run += 1 }
                if run - index == length { return run }
                index = run
            } else {
                index += 1
            }
        }
        return nil
    }

    /// Finds the `$$` that closes display math, before a blank line.
    private static func closingDisplay(_ chars: [Unicode.Scalar], from start: Int, blankLineFollows: (Int) -> Bool) -> Int? {
        var index = start
        while index + 1 < chars.count {
            let scalar = chars[index]
            if scalar == "\n" && blankLineFollows(index) { return nil }
            if scalar == "\\" { index += 2; continue }
            if scalar == "$" && chars[index + 1] == "$" { return index }
            index += 1
        }
        return nil
    }

    /// Finds the `$` that closes inline math. The opening `$` must be followed by
    /// a non-space; the closing one must follow a non-space and not be followed by
    /// a digit, so prices like "$5 and $10" stay text.
    private static let digits: ClosedRange<Unicode.Scalar> = "0"..."9"

    private static func closingInline(_ chars: [Unicode.Scalar], from start: Int, blankLineFollows: (Int) -> Bool) -> Int? {
        guard start < chars.count else { return nil }
        let first = chars[start]
        if first == " " || first == "\t" || first == "\n" || first == "\r" || first == "$" { return nil }
        var index = start
        while index < chars.count {
            let scalar = chars[index]
            if scalar == "\n" && blankLineFollows(index) { return nil }
            if scalar == "\\" { index += 2; continue }
            if scalar == "$" {
                let before = chars[index - 1]
                let afterIsDigit = index + 1 < chars.count && digits.contains(chars[index + 1])
                if before != " " && before != "\t" && before != "\n" && !afterIsDigit {
                    return index
                }
            }
            index += 1
        }
        return nil
    }
}
