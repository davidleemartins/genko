import Foundation

/// The editor's centered writing column.
public enum WritingColumn {
    /// Characters per line the column aims for, unless Settings says otherwise.
    public static let targetCharacters: Double = 72

    /// The line widths Settings offers, in characters.
    public static let characterRange: ClosedRange<Double> = 50...100

    /// The smallest margin on each side, in points.
    public static let minimumMargin: Double = 32

    /// The horizontal inset that centers a column of `characters` (by default
    /// `targetCharacters`) in a view of `viewWidth` points, given the average
    /// width of a character. `characters` is kept within `characterRange`.
    public static func horizontalInset(viewWidth: Double, averageCharacterWidth: Double,
                                       characters: Double = targetCharacters) -> Double {
        let characters = min(max(characters, characterRange.lowerBound), characterRange.upperBound)
        let columnWidth = characters * averageCharacterWidth
        let inset = (viewWidth - columnWidth) / 2
        return max(minimumMargin, inset.rounded(.down))
    }
}
