import Foundation

/// A text change produced by a formatting command.
public struct TextEdit: Equatable, Sendable {
    /// The range to replace, in the text before the edit.
    public var range: NSRange
    public var replacement: String
    /// The selection to set after the edit, in the text after the edit.
    public var selection: NSRange

    public init(range: NSRange, replacement: String, selection: NSRange) {
        self.range = range
        self.replacement = replacement
        self.selection = selection
    }
}

/// The Format menu's commands, as pure text transformations.
public enum MarkdownFormatting {
    public enum Inline: Sendable {
        case bold, italic, strikethrough, code

        var marker: String {
            switch self {
            case .bold: return "**"
            case .italic: return "*"
            case .strikethrough: return "~~"
            case .code: return "`"
            }
        }

        var placeholder: String {
            switch self {
            case .bold: return "bold text"
            case .italic: return "italic text"
            case .strikethrough: return "struck text"
            case .code: return "code"
            }
        }
    }

    public enum LinePrefix: Equatable, Sendable {
        case heading(Int)
        case quote
        case bulletedList
        case numberedList
    }

    // MARK: Inline wrapping

    /// Wraps the selection in a marker, or removes the marker if the selection is
    /// already wrapped. With no selection, inserts a selected placeholder.
    public static func toggleInline(_ style: Inline, in text: NSString, selection: NSRange) -> TextEdit {
        let marker = style.marker
        let markerLength = (marker as NSString).length

        // Markers just outside the selection: **|text|**
        if selection.location >= markerLength, NSMaxRange(selection) + markerLength <= text.length {
            let before = text.substring(with: NSRange(location: selection.location - markerLength, length: markerLength))
            let after = text.substring(with: NSRange(location: NSMaxRange(selection), length: markerLength))
            if before == marker && after == marker && !isLongerMarker(style, in: text, outside: selection) {
                let outer = NSRange(location: selection.location - markerLength, length: selection.length + 2 * markerLength)
                let inner = text.substring(with: selection)
                return TextEdit(range: outer, replacement: inner,
                                selection: NSRange(location: outer.location, length: selection.length))
            }
        }

        // Markers inside the selection: |**text**|
        if selection.length >= 2 * markerLength {
            let selected = text.substring(with: selection)
            if selected.hasPrefix(marker) && selected.hasSuffix(marker) && !isLongerMarker(style, inside: selected) {
                let inner = (selected as NSString).substring(with: NSRange(location: markerLength, length: (selected as NSString).length - 2 * markerLength))
                return TextEdit(range: selection, replacement: inner,
                                selection: NSRange(location: selection.location, length: (inner as NSString).length))
            }
        }

        if selection.length == 0 {
            let placeholder = style.placeholder
            return TextEdit(range: selection, replacement: marker + placeholder + marker,
                            selection: NSRange(location: selection.location + markerLength, length: (placeholder as NSString).length))
        }

        // Keep surrounding whitespace outside the markers: "**word** " not "**word **".
        let selected = text.substring(with: selection)
        let trimmed = selected.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !trimmed.isEmpty else {
            return TextEdit(range: selection, replacement: selected, selection: selection)
        }
        let leading = (selected as NSString).range(of: trimmed).location
        let core = NSRange(location: selection.location + leading, length: (trimmed as NSString).length)
        return TextEdit(range: core, replacement: marker + trimmed + marker,
                        selection: NSRange(location: core.location + markerLength, length: core.length))
    }

    /// Italic's "*" is part of bold's "**", so `*` around `**bold**` isn't italic.
    private static func isLongerMarker(_ style: Inline, in text: NSString, outside selection: NSRange) -> Bool {
        guard style == .italic else { return false }
        let beforeIndex = selection.location - 2
        let afterIndex = NSMaxRange(selection) + 1
        let starBefore = beforeIndex >= 0 && text.character(at: beforeIndex) == 0x2A
        let starAfter = afterIndex < text.length && text.character(at: afterIndex) == 0x2A
        // "***x***" is bold italic, so removing one star on each side is fine.
        let tripleBefore = beforeIndex >= 1 && text.character(at: beforeIndex - 1) == 0x2A
        return starBefore && starAfter && !tripleBefore
    }

    private static func isLongerMarker(_ style: Inline, inside selected: String) -> Bool {
        guard style == .italic else { return false }
        return selected.hasPrefix("**") && selected.hasSuffix("**") && !selected.hasPrefix("***")
    }

    // MARK: Links

    /// Turns the selection into a link. The URL placeholder is selected so it
    /// can be typed over. If the selection is itself a URL, it becomes the
    /// destination and the cursor goes to the link text.
    public static func link(in text: NSString, selection: NSRange) -> TextEdit {
        let selected = text.substring(with: selection)
        let trimmed = selected.trimmingCharacters(in: .whitespacesAndNewlines)
        if looksLikeURL(trimmed) {
            let replacement = "[](\(trimmed))"
            return TextEdit(range: selection, replacement: replacement,
                            selection: NSRange(location: selection.location + 1, length: 0))
        }
        let label = selected.isEmpty ? "link text" : selected
        let labelLength = (label as NSString).length
        let replacement = "[\(label)](https://)"
        if selected.isEmpty {
            return TextEdit(range: selection, replacement: replacement,
                            selection: NSRange(location: selection.location + 1, length: labelLength))
        }
        // Select the "https://" placeholder.
        return TextEdit(range: selection, replacement: replacement,
                        selection: NSRange(location: selection.location + labelLength + 3, length: 8))
    }

    static func looksLikeURL(_ string: String) -> Bool {
        guard !string.isEmpty, !string.contains(where: \.isWhitespace) else { return false }
        let lower = string.lowercased()
        return lower.hasPrefix("http://") || lower.hasPrefix("https://") || lower.hasPrefix("mailto:") || lower.hasPrefix("www.")
    }

    // MARK: Code blocks

    /// Wraps the selected lines in a ``` fence, or inserts an empty fence.
    public static func codeBlock(in text: NSString, selection: NSRange) -> TextEdit {
        let lines = text.lineRange(for: selection)
        var body = text.substring(with: lines)
        let hadTrailingNewline = body.hasSuffix("\n")
        if hadTrailingNewline { body.removeLast() }
        if selection.length == 0 && body.trimmingCharacters(in: .whitespaces).isEmpty {
            let replacement = "```\n\n```" + (hadTrailingNewline ? "\n" : "")
            return TextEdit(range: lines, replacement: replacement,
                            selection: NSRange(location: lines.location + 4, length: 0))
        }
        let replacement = "```\n" + body + "\n```" + (hadTrailingNewline ? "\n" : "")
        return TextEdit(range: lines, replacement: replacement,
                        selection: NSRange(location: lines.location + 4, length: (body as NSString).length))
    }

    // MARK: Line prefixes

    /// Adds or removes a prefix on every line the selection touches.
    ///
    /// If every non-blank line already has the prefix, it's removed (a toggle).
    /// Headings replace any other heading level instead of stacking.
    public static func toggleLinePrefix(_ prefix: LinePrefix, in text: NSString, selection: NSRange) -> TextEdit {
        let block = text.lineRange(for: selection)
        let blockText = text.substring(with: block)
        var lines = blockText.components(separatedBy: "\n")
        let endsWithNewline = blockText.hasSuffix("\n")
        if endsWithNewline { lines.removeLast() }

        let contentLines = lines.enumerated().filter { !$0.element.trimmingCharacters(in: .whitespaces).isEmpty }
        let allHavePrefix = !contentLines.isEmpty && contentLines.allSatisfy { existingPrefix(prefix, of: $0.element) != nil }

        var number = 1
        let newLines: [String] = lines.map { line in
            if line.trimmingCharacters(in: .whitespaces).isEmpty { return line }
            if allHavePrefix {
                let length = existingPrefix(prefix, of: line) ?? 0
                return String(line.dropFirst(length))
            }
            let stripped = String(line.dropFirst(strippablePrefixLength(for: prefix, in: line)))
            defer { number += 1 }
            switch prefix {
            case .heading(let level):
                return String(repeating: "#", count: min(max(level, 1), 6)) + " " + stripped
            case .quote:
                return "> " + line
            case .bulletedList:
                return "- " + stripped
            case .numberedList:
                return "\(number). " + stripped
            }
        }

        var replacement = newLines.joined(separator: "\n")
        if endsWithNewline { replacement += "\n" }
        let replacementLength = (replacement as NSString).length
        let newSelection: NSRange
        if selection.length == 0 && lines.count == 1 {
            // Keep the cursor at the same place in the line's text.
            let oldPrefix = (lines[0] as NSString).length
            let newPrefix = (newLines[0] as NSString).length
            let offsetInLine = selection.location - block.location
            let shifted = max(0, offsetInLine + (newPrefix - oldPrefix))
            let lineLength = newPrefix
            newSelection = NSRange(location: block.location + min(shifted, lineLength), length: 0)
        } else {
            newSelection = NSRange(location: block.location, length: replacementLength - (endsWithNewline ? 1 : 0))
        }
        return TextEdit(range: block, replacement: replacement, selection: newSelection)
    }

    /// The length of `prefix` at the start of `line`, or nil if it isn't there.
    static func existingPrefix(_ prefix: LinePrefix, of line: String) -> Int? {
        switch prefix {
        case .heading(let level):
            let hashes = String(repeating: "#", count: level)
            if line.hasPrefix(hashes + " ") && !line.hasPrefix(hashes + "#") {
                return level + 1
            }
            return nil
        case .quote:
            if line.hasPrefix("> ") { return 2 }
            if line.hasPrefix(">") { return 1 }
            return nil
        case .bulletedList:
            for marker in ["- ", "* ", "+ "] where line.hasPrefix(marker) {
                return 2
            }
            return nil
        case .numberedList:
            return numberedPrefixLength(line)
        }
    }

    /// Prefixes that a new prefix replaces rather than stacks on.
    private static func strippablePrefixLength(for prefix: LinePrefix, in line: String) -> Int {
        switch prefix {
        case .heading:
            let hashes = line.prefix(while: { $0 == "#" }).count
            if (1...6).contains(hashes), line.dropFirst(hashes).first == " " {
                return hashes + 1
            }
            return 0
        case .bulletedList:
            return numberedPrefixLength(line) ?? 0
        case .numberedList:
            for marker in ["- ", "* ", "+ "] where line.hasPrefix(marker) {
                return 2
            }
            return 0
        case .quote:
            return 0
        }
    }

    private static func numberedPrefixLength(_ line: String) -> Int? {
        let digits = line.prefix(while: { $0.isASCII && $0.isNumber })
        guard (1...9).contains(digits.count) else { return nil }
        let rest = line.dropFirst(digits.count)
        guard let delimiter = rest.first, delimiter == "." || delimiter == ")",
              rest.dropFirst().first == " " else { return nil }
        return digits.count + 2
    }

    // MARK: Tables

    /// Inserts a Markdown table with a header row and `rows` body rows, separated
    /// from the text around it by blank lines. The first header cell is selected.
    public static func table(rows: Int, columns: Int, in text: NSString, selection: NSRange) -> TextEdit {
        let rows = min(max(rows, 1), 50)
        let columns = min(max(columns, 1), 20)
        let headers = (1...columns).map { "Column \($0)" }
        var lines = ["| " + headers.joined(separator: " | ") + " |"]
        lines.append("|" + String(repeating: " --- |", count: columns))
        let emptyRow = "|" + String(repeating: "   |", count: columns)
        lines.append(contentsOf: Array(repeating: emptyRow, count: rows))
        let table = lines.joined(separator: "\n")

        let start = selection.location
        let end = NSMaxRange(selection)
        let before: String
        if start == 0 || text.substring(to: start).hasSuffix("\n\n") {
            before = ""
        } else if text.substring(to: start).hasSuffix("\n") {
            before = "\n"
        } else {
            before = "\n\n"
        }
        let rest = text.substring(from: end)
        let after: String
        if rest.isEmpty {
            after = "\n"
        } else if rest.hasPrefix("\n\n") {
            after = ""
        } else if rest.hasPrefix("\n") {
            after = "\n"
        } else {
            after = "\n\n"
        }

        let replacement = before + table + after
        let firstCell = start + (before as NSString).length + 2
        return TextEdit(
            range: selection,
            replacement: replacement,
            selection: NSRange(location: firstCell, length: (headers[0] as NSString).length)
        )
    }
}
