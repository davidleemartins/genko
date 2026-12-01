import Foundation

/// The counts shown in the status area and the statistics popover.
public struct TextCounts: Equatable, Sendable {
    public var characters: Int
    public var charactersExcludingSpaces: Int
    public var words: Int
    public var sentences: Int
    public var paragraphs: Int
    /// Minutes to read the text at ``TextStatistics/wordsPerMinute``, rounded up.
    public var readingMinutes: Int

    public init(characters: Int = 0, charactersExcludingSpaces: Int = 0, words: Int = 0,
                sentences: Int = 0, paragraphs: Int = 0, readingMinutes: Int = 0) {
        self.characters = characters
        self.charactersExcludingSpaces = charactersExcludingSpaces
        self.words = words
        self.sentences = sentences
        self.paragraphs = paragraphs
        self.readingMinutes = readingMinutes
    }

    public static let zero = TextCounts()
}

/// Counts used by the status area.
public enum TextStatistics {
    /// A typical silent reading speed for prose.
    public static let wordsPerMinute = 230

    /// The number of words in `text`, using the system's word boundaries,
    /// so punctuation and Markdown marks on their own don't count as words.
    public static func wordCount(_ text: String) -> Int {
        var count = 0
        text.enumerateSubstrings(
            in: text.startIndex..<text.endIndex,
            options: [.byWords, .substringNotRequired]
        ) { _, _, _, _ in
            count += 1
        }
        return count
    }

    /// Every count for `text`. Line breaks aren't counted as characters.
    public static func counts(_ text: String) -> TextCounts {
        var counts = TextCounts()
        for character in text where !character.isNewline {
            counts.characters += 1
            if !character.isWhitespace {
                counts.charactersExcludingSpaces += 1
            }
        }
        counts.words = wordCount(text)
        counts.sentences = sentenceCount(text)
        counts.paragraphs = paragraphCount(text)
        counts.readingMinutes = readingMinutes(words: counts.words)
        return counts
    }

    public static func readingMinutes(words: Int) -> Int {
        guard words > 0 else { return 0 }
        return max(1, Int((Double(words) / Double(wordsPerMinute)).rounded(.up)))
    }

    /// Sentences that hold at least one letter or digit, so a lone `---` or `>` isn't one.
    static func sentenceCount(_ text: String) -> Int {
        var count = 0
        text.enumerateSubstrings(in: text.startIndex..<text.endIndex, options: .bySentences) { sentence, _, _, _ in
            if let sentence, sentence.contains(where: { $0.isLetter || $0.isNumber }) {
                count += 1
            }
        }
        return count
    }

    /// Runs of non-blank lines that hold at least one letter or digit.
    static func paragraphCount(_ text: String) -> Int {
        var count = 0
        var inParagraph = false
        var hasContent = false
        for line in text.split(omittingEmptySubsequences: false, whereSeparator: \.isNewline) {
            let blank = line.allSatisfy(\.isWhitespace)
            if blank {
                if inParagraph && hasContent { count += 1 }
                inParagraph = false
                hasContent = false
            } else {
                inParagraph = true
                if line.contains(where: { $0.isLetter || $0.isNumber }) { hasContent = true }
            }
        }
        if inParagraph && hasContent { count += 1 }
        return count
    }
}
