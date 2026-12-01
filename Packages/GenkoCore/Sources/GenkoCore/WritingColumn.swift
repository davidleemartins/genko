import Foundation

/// The editor's centered writing column.
public enum WritingColumn {
    /// Characters per line the column aims for.
    public static let targetCharacters: Double = 72

    /// The smallest margin on each side, in points.
    public static let minimumMargin: Double = 32

    /// The horizontal inset that centers a column of `targetCharacters` in a
    /// view of `viewWidth` points, given the average width of a character.
    public static func horizontalInset(viewWidth: Double, averageCharacterWidth: Double) -> Double {
        let columnWidth = targetCharacters * averageCharacterWidth
        let inset = (viewWidth - columnWidth) / 2
        return max(minimumMargin, inset.rounded(.down))
    }
}
