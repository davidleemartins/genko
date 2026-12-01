import Foundation

extension TextStyle {
    /// The style packed into one integer, so it can be stored as a text attribute.
    public var packed: Int {
        Int(traits.rawValue) | (headingLevel << 16)
    }

    public init(packed: Int) {
        self.init(
            traits: MarkdownTraits(rawValue: UInt32(truncatingIfNeeded: packed & 0xFFFF)),
            headingLevel: min(max(packed >> 16, 0), 6)
        )
    }
}

/// Picks the style for text typed before the styler has caught up.
///
/// New text should look the way it will once styled, as near as can be told
/// from the character before it. Block styles carry on (a heading stays a
/// heading), but a closing mark ends inline styles: after `**bold**`, new text
/// is plain, not bold.
public enum TypingStyle {
    /// Traits that belong to a whole line or block.
    static let blockTraits: MarkdownTraits = [.codeBlock, .blockQuote, .table]
    /// Traits that belong to a run of text inside a line.
    static let inlineTraits: MarkdownTraits = [.emphasis, .strong, .strikethrough, .inlineCode, .link]

    /// The style for text typed right after a character styled `before`.
    ///
    /// - Parameters:
    ///   - before: the style of the character before the insertion point, or
    ///     `nil` at the start of the text.
    ///   - afterLineBreak: whether that character ends a line, so the new text
    ///     starts a line of its own.
    public static func style(after before: TextStyle?, afterLineBreak: Bool) -> TextStyle {
        guard let before else { return .plain }
        if afterLineBreak {
            // A new line keeps only a code block going. Anything else waits for the styler.
            return TextStyle(traits: before.traits.intersection(.codeBlock))
        }
        var traits = before.traits.intersection(blockTraits)
        if !before.traits.contains(.syntaxMark) && !before.traits.contains(.listMarker) {
            traits.formUnion(before.traits.intersection(inlineTraits))
        }
        return TextStyle(traits: traits, headingLevel: before.headingLevel)
    }
}
