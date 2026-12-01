import SwiftUI

/// Sends a Format command to the focused editor.
private func send(_ action: Selector) {
    NSApp.sendAction(action, to: nil, from: nil)
}

/// The Format menu.
struct FormatCommands: Commands {
    var body: some Commands {
        CommandMenu("Format") {
            Button("Bold") { send(#selector(GenkoTextView.formatBold(_:))) }
                .keyboardShortcut("b")
            Button("Italic") { send(#selector(GenkoTextView.formatItalic(_:))) }
                .keyboardShortcut("i")
            Button("Strikethrough") { send(#selector(GenkoTextView.formatStrikethrough(_:))) }
                .keyboardShortcut("x", modifiers: [.command, .shift])
            Button("Inline Code") { send(#selector(GenkoTextView.formatInlineCode(_:))) }
                .keyboardShortcut("c", modifiers: [.command, .shift])
            Button("Link") { send(#selector(GenkoTextView.formatLink(_:))) }
                .keyboardShortcut("k")

            Divider()

            Menu("Heading") {
                Button("Heading 1") { send(#selector(GenkoTextView.formatHeading1(_:))) }
                    .keyboardShortcut("1")
                Button("Heading 2") { send(#selector(GenkoTextView.formatHeading2(_:))) }
                    .keyboardShortcut("2")
                Button("Heading 3") { send(#selector(GenkoTextView.formatHeading3(_:))) }
                    .keyboardShortcut("3")
                Button("Heading 4") { send(#selector(GenkoTextView.formatHeading4(_:))) }
                    .keyboardShortcut("4")
                Button("Heading 5") { send(#selector(GenkoTextView.formatHeading5(_:))) }
                    .keyboardShortcut("5")
                Button("Heading 6") { send(#selector(GenkoTextView.formatHeading6(_:))) }
                    .keyboardShortcut("6")
            }
            Button("Block Quote") { send(#selector(GenkoTextView.formatQuote(_:))) }
                .keyboardShortcut("'")
            Button("Code Block") { send(#selector(GenkoTextView.formatCodeBlock(_:))) }
                .keyboardShortcut("c", modifiers: [.command, .option])
            Button("Bulleted List") { send(#selector(GenkoTextView.formatBulletedList(_:))) }
                .keyboardShortcut("8", modifiers: [.command, .shift])
            Button("Numbered List") { send(#selector(GenkoTextView.formatNumberedList(_:))) }
                .keyboardShortcut("7", modifiers: [.command, .shift])
        }
    }
}

/// Preview, theme and word count, at the top of the View menu.
struct GenkoViewCommands: Commands {
    @AppStorage(PreferenceKey.theme) private var themeName = AppTheme.system.rawValue
    @AppStorage(PreferenceKey.showWordCount) private var showWordCount = true
    @AppStorage(PreferenceKey.previewLayout) private var layoutName = PreviewLayout.sideBySide.rawValue
    @FocusedBinding(\.previewVisible) private var previewVisible

    var body: some Commands {
        CommandGroup(before: .toolbar) {
            // ⌘P is Print, so the preview takes ⌥⌘P.
            Toggle("Show Preview", isOn: Binding(
                get: { previewVisible ?? false },
                set: { previewVisible = $0 }
            ))
            .keyboardShortcut("p", modifiers: [.command, .option])
            .disabled(previewVisible == nil)
            Picker("Preview Layout", selection: $layoutName) {
                ForEach(PreviewLayout.allCases) { layout in
                    Text(layout.title).tag(layout.rawValue)
                }
            }
            Divider()
            Picker("Theme", selection: $themeName) {
                ForEach(AppTheme.allCases) { theme in
                    Text(theme.title).tag(theme.rawValue)
                }
            }
            Toggle("Show Word Count", isOn: $showWordCount)
            Divider()
        }
    }
}
