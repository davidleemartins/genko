import Foundation

/// Draft Mode lets you only add text. An edit is allowed when every character
/// it replaces is still there afterwards, in the same order. Typing and pasting
/// at the insertion point are allowed, and so is wrapping a selection in Markdown
/// marks. Deleting, cutting and typing over a selection are not.
public enum DraftMode {
    /// Whether replacing `original` with `replacement` only adds characters.
    public static func allows(replacing original: String, with replacement: String) -> Bool {
        if original.isEmpty { return true }
        let old = Array(original.utf16)
        let new = Array(replacement.utf16)
        guard new.count >= old.count else { return false }
        var index = 0
        for unit in new where index < old.count && unit == old[index] {
            index += 1
        }
        return index == old.count
    }
}
