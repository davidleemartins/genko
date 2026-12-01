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
        ])
    }
}
