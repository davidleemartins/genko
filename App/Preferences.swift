import GenkoCore
import SwiftUI

/// UserDefaults keys for Genko's settings.
enum PreferenceKey {
    static let theme = "theme"
    static let showWordCount = "showWordCount"
    static let continuousSpellChecking = "continuousSpellChecking"
    static let grammarChecking = "grammarChecking"
    static let showPreview = "showPreview"
    static let previewLayout = "previewLayout"
    static let focusMode = "focusMode"
    static let focusUnit = "focusUnit"
    static let typewriterScrolling = "typewriterScrolling"
    static let statusStat = "statusStat"
    static let editorFont = "editorFont"
    static let fontSize = "fontSize"
    static let lineWidth = "lineWidth"
    static let focusDim = "focusDim"
    static let draftMode = "draftMode"

    static let all = [
        theme, showWordCount, continuousSpellChecking, grammarChecking, showPreview, previewLayout,
        focusMode, focusUnit, typewriterScrolling, statusStat, editorFont, fontSize, lineWidth, focusDim, draftMode,
    ]
}

enum Preferences {
    static func registerDefaults() {
        UserDefaults.standard.register(defaults: [
            PreferenceKey.theme: AppTheme.system.rawValue,
            PreferenceKey.showWordCount: true,
            PreferenceKey.continuousSpellChecking: true,
            PreferenceKey.grammarChecking: true,
            PreferenceKey.showPreview: false,
            PreferenceKey.previewLayout: PreviewLayout.sideBySide.rawValue,
            PreferenceKey.focusMode: false,
            PreferenceKey.focusUnit: FocusUnit.sentence.rawValue,
            PreferenceKey.typewriterScrolling: false,
            PreferenceKey.statusStat: StatusStat.words.rawValue,
            PreferenceKey.editorFont: EditorFont.system.rawValue,
            PreferenceKey.fontSize: EditorTextSettings.defaultSize,
            PreferenceKey.lineWidth: WritingColumn.targetCharacters,
            PreferenceKey.focusDim: FocusDim.medium.rawValue,
            PreferenceKey.draftMode: false,
        ])
        applyTestDefaults()
    }

    /// UI tests set preferences with `GENKO_TEST_DEFAULTS`, as `key=value;key=value`.
    /// They're saved like a user's own settings, so the app can still change them.
    /// (A `-key value` launch argument would override every later change.)
    private static func applyTestDefaults() {
        guard let spec = ProcessInfo.processInfo.environment["GENKO_TEST_DEFAULTS"] else { return }
        let defaults = UserDefaults.standard
        // Each test starts from the defaults, whatever an earlier test changed.
        for key in PreferenceKey.all {
            defaults.removeObject(forKey: key)
        }
        for pair in spec.split(separator: ";") {
            let parts = pair.split(separator: "=", maxSplits: 1).map(String.init)
            guard parts.count == 2 else { continue }
            switch parts[1] {
            case "YES": defaults.set(true, forKey: parts[0])
            case "NO": defaults.set(false, forKey: parts[0])
            default:
                if let number = Double(parts[1]) {
                    defaults.set(number, forKey: parts[0])
                } else {
                    defaults.set(parts[1], forKey: parts[0])
                }
            }
        }
    }
}
