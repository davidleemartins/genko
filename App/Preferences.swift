import SwiftUI

/// UserDefaults keys for Genko's settings.
enum PreferenceKey {
    static let theme = "theme"
    static let showWordCount = "showWordCount"
    static let continuousSpellChecking = "continuousSpellChecking"
    static let grammarChecking = "grammarChecking"
    static let showPreview = "showPreview"
    static let previewLayout = "previewLayout"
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
        ])
    }
}
