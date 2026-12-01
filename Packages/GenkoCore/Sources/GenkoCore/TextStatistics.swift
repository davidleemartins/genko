import Foundation

/// Counts used by the status area.
public enum TextStatistics {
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
}
