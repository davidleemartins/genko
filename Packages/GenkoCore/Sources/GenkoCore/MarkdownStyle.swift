import Foundation

/// Character-level traits the live styler assigns to Markdown source.
public struct MarkdownTraits: OptionSet, Hashable, Sendable {
    public let rawValue: UInt32

    public init(rawValue: UInt32) {
        self.rawValue = rawValue
    }

    public static let emphasis = MarkdownTraits(rawValue: 1 << 0)
    public static let strong = MarkdownTraits(rawValue: 1 << 1)
    public static let strikethrough = MarkdownTraits(rawValue: 1 << 2)
    public static let inlineCode = MarkdownTraits(rawValue: 1 << 3)
    public static let codeBlock = MarkdownTraits(rawValue: 1 << 4)
    /// Link or image text.
    public static let link = MarkdownTraits(rawValue: 1 << 5)
    /// The `(url "title")` part of a link or image.
    public static let linkDestination = MarkdownTraits(rawValue: 1 << 6)
    public static let blockQuote = MarkdownTraits(rawValue: 1 << 7)
    /// A list bullet, number or task checkbox.
    public static let listMarker = MarkdownTraits(rawValue: 1 << 8)
    /// Syntax characters such as `#`, `*`, `_`, backticks, `>` and link brackets. Shown dimmed.
    public static let syntaxMark = MarkdownTraits(rawValue: 1 << 9)
    public static let thematicBreak = MarkdownTraits(rawValue: 1 << 10)
    public static let html = MarkdownTraits(rawValue: 1 << 11)
    public static let table = MarkdownTraits(rawValue: 1 << 12)

    static let bitCount = 13
}

/// The combined style of a run of characters.
public struct TextStyle: Hashable, Sendable {
    public var traits: MarkdownTraits
    /// 1–6 inside a heading, otherwise 0.
    public var headingLevel: Int

    public init(traits: MarkdownTraits = [], headingLevel: Int = 0) {
        self.traits = traits
        self.headingLevel = headingLevel
    }

    public static let plain = TextStyle()

    public var isPlain: Bool {
        traits.isEmpty && headingLevel == 0
    }
}

/// A range of text with one style. Ranges are UTF-16 offsets, as in `NSString`.
public struct StyledRun: Equatable, Sendable, CustomStringConvertible {
    public var range: NSRange
    public var style: TextStyle

    public init(range: NSRange, style: TextStyle) {
        self.range = range
        self.style = style
    }

    public var description: String {
        "\(range.location)+\(range.length) h\(style.headingLevel) \(String(style.traits.rawValue, radix: 2))"
    }
}
