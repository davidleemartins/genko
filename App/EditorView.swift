import SwiftUI

/// A document window: the editor and, below it, the word count.
struct EditorView: View {
    let document: MarkdownDocument

    @StateObject private var controller = EditorController()
    @AppStorage(PreferenceKey.theme) private var themeName = AppTheme.system.rawValue
    @AppStorage(PreferenceKey.showWordCount) private var showWordCount = true

    private var theme: AppTheme {
        AppTheme(rawValue: themeName) ?? .system
    }

    var body: some View {
        VStack(spacing: 0) {
            MarkdownEditor(document: document, controller: controller, palette: theme.palette)
            if showWordCount {
                StatusBar(wordCount: controller.wordCount)
            }
        }
        .background(Color(nsColor: theme.palette.background))
        .frame(minWidth: 480, minHeight: 360)
        .onAppear { AppearanceSync.apply(theme) }
        .onChange(of: themeName) { AppearanceSync.apply(theme) }
    }
}

/// The slim bar under the editor.
struct StatusBar: View {
    let wordCount: Int

    var body: some View {
        HStack {
            Spacer()
            Text(wordCount == 1 ? "1 word" : "\(wordCount.formatted()) words")
                .font(.system(size: 11))
                .foregroundStyle(.secondary)
                .monospacedDigit()
                .accessibilityLabel(wordCount == 1 ? "1 word" : "\(wordCount) words")
        }
        .padding(.horizontal, 14)
        .frame(height: 24)
    }
}

/// Sets the app's light or dark appearance from the chosen theme.
enum AppearanceSync {
    static func apply(_ theme: AppTheme) {
        switch theme.colorScheme {
        case .light: NSApp.appearance = NSAppearance(named: .aqua)
        case .dark: NSApp.appearance = NSAppearance(named: .darkAqua)
        default: NSApp.appearance = nil
        }
    }
}
