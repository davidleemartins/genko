import GenkoCore
import SwiftUI

/// Sends a Format command to the focused editor.
func sendFormat(_ action: Selector) {
    NSApp.sendAction(action, to: nil, from: nil)
}

/// The Format menu.
struct FormatCommands: Commands {
    @FocusedBinding(\.tableSheetVisible) private var tableSheetVisible

    var body: some Commands {
        CommandMenu("Format") {
            Button("Bold") { sendFormat(#selector(GenkoTextView.formatBold(_:))) }
                .keyboardShortcut("b")
            Button("Italic") { sendFormat(#selector(GenkoTextView.formatItalic(_:))) }
                .keyboardShortcut("i")
            Button("Strikethrough") { sendFormat(#selector(GenkoTextView.formatStrikethrough(_:))) }
                .keyboardShortcut("x", modifiers: [.command, .shift])
            Button("Inline Code") { sendFormat(#selector(GenkoTextView.formatInlineCode(_:))) }
                .keyboardShortcut("c", modifiers: [.command, .shift])
            Button("Link") { sendFormat(#selector(GenkoTextView.formatLink(_:))) }
                .keyboardShortcut("k")

            Divider()

            Menu("Heading") {
                Button("Heading 1") { sendFormat(#selector(GenkoTextView.formatHeading1(_:))) }
                    .keyboardShortcut("1")
                Button("Heading 2") { sendFormat(#selector(GenkoTextView.formatHeading2(_:))) }
                    .keyboardShortcut("2")
                Button("Heading 3") { sendFormat(#selector(GenkoTextView.formatHeading3(_:))) }
                    .keyboardShortcut("3")
                Button("Heading 4") { sendFormat(#selector(GenkoTextView.formatHeading4(_:))) }
                    .keyboardShortcut("4")
                Button("Heading 5") { sendFormat(#selector(GenkoTextView.formatHeading5(_:))) }
                    .keyboardShortcut("5")
                Button("Heading 6") { sendFormat(#selector(GenkoTextView.formatHeading6(_:))) }
                    .keyboardShortcut("6")
            }
            Button("Block Quote") { sendFormat(#selector(GenkoTextView.formatQuote(_:))) }
                .keyboardShortcut("'")
            Button("Code Block") { sendFormat(#selector(GenkoTextView.formatCodeBlock(_:))) }
                .keyboardShortcut("c", modifiers: [.command, .option])
            Button("Bulleted List") { sendFormat(#selector(GenkoTextView.formatBulletedList(_:))) }
                .keyboardShortcut("8", modifiers: [.command, .shift])
            Button("Numbered List") { sendFormat(#selector(GenkoTextView.formatNumberedList(_:))) }
                .keyboardShortcut("7", modifiers: [.command, .shift])

            Divider()

            Button("Insert Table…") { tableSheetVisible = true }
                .disabled(tableSheetVisible == nil)
        }
    }
}

/// Preview, theme and word count, at the top of the View menu.
struct GenkoViewCommands: Commands {
    @AppStorage(PreferenceKey.theme) private var themeName = AppTheme.system.rawValue
    @AppStorage(PreferenceKey.showWordCount) private var showWordCount = true
    @AppStorage(PreferenceKey.previewLayout) private var layoutName = PreviewLayout.sideBySide.rawValue
    @AppStorage(PreferenceKey.focusMode) private var focusMode = false
    @AppStorage(PreferenceKey.focusUnit) private var focusUnitName = FocusUnit.sentence.rawValue
    @AppStorage(PreferenceKey.typewriterScrolling) private var typewriterScrolling = false
    @AppStorage(PreferenceKey.draftMode) private var draftMode = false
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
            Toggle("Show Status Bar", isOn: $showWordCount)
            Divider()
            Toggle("Focus Mode", isOn: $focusMode)
                .keyboardShortcut("f", modifiers: [.command, .shift])
            Picker("Focus On", selection: $focusUnitName) {
                Text("Sentence").tag(FocusUnit.sentence.rawValue)
                Text("Paragraph").tag(FocusUnit.paragraph.rawValue)
            }
            Toggle("Typewriter Scrolling", isOn: $typewriterScrolling)
                .keyboardShortcut("t", modifiers: [.command, .shift])
            Toggle("Draft Mode", isOn: $draftMode)
                .keyboardShortcut("d", modifiers: [.command, .shift])
            Divider()
        }
    }
}
