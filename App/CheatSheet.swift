import AppKit
import SwiftUI

/// Help → Markdown Cheat Sheet: one small window that lists the Markdown Genko
/// understands, with the Format menu shortcut where there is one.
enum CheatSheet {
    private static var window: NSWindow?

    @MainActor
    static func show() {
        if window == nil {
            let window = NSWindow(contentViewController: NSHostingController(rootView: CheatSheetView()))
            window.title = "Markdown Cheat Sheet"
            window.styleMask = [.titled, .closable, .miniaturizable, .resizable]
            window.setContentSize(NSSize(width: 520, height: 640))
            window.isReleasedWhenClosed = false
            window.setFrameAutosaveName("MarkdownCheatSheet")
            self.window = window
        }
        if window?.isVisible == false { window?.center() }
        window?.makeKeyAndOrderFront(nil)
    }
}

struct CheatSheetView: View {
    struct Entry: Identifiable {
        let id = UUID()
        let syntax: String
        let meaning: String
        var shortcut: String? = nil
    }

    struct Section: Identifiable {
        let id = UUID()
        let title: String
        let entries: [Entry]
    }

    static let sections: [Section] = [
        Section(title: "Text", entries: [
            Entry(syntax: "**bold**", meaning: "Bold", shortcut: "⌘B"),
            Entry(syntax: "*italic*", meaning: "Italic", shortcut: "⌘I"),
            Entry(syntax: "~~struck~~", meaning: "Strikethrough", shortcut: "⇧⌘X"),
            Entry(syntax: "`code`", meaning: "Inline code", shortcut: "⇧⌘C"),
            Entry(syntax: "[title](https://…)", meaning: "Link", shortcut: "⌘K"),
            Entry(syntax: "![description](picture.png)", meaning: "Image"),
        ]),
        Section(title: "Blocks", entries: [
            Entry(syntax: "# Title", meaning: "Heading 1, up to ###### for heading 6", shortcut: "⌘1 to ⌘6"),
            Entry(syntax: "> words", meaning: "Block quote"),
            Entry(syntax: "```\ncode\n```", meaning: "Code block"),
            Entry(syntax: "---", meaning: "Horizontal rule"),
        ]),
        Section(title: "Lists", entries: [
            Entry(syntax: "- item", meaning: "Bulleted list"),
            Entry(syntax: "1. item", meaning: "Numbered list"),
            Entry(syntax: "- [ ] to do\n- [x] done", meaning: "Task list"),
        ]),
        Section(title: "Tables", entries: [
            Entry(syntax: "| A | B |\n| - | - |\n| 1 | 2 |", meaning: "Table, or use Insert Table… in the Format menu"),
        ]),
        Section(title: "Extras", entries: [
            Entry(syntax: "Text[^1]\n\n[^1]: The note.", meaning: "Footnote"),
            Entry(syntax: "$x^2$", meaning: "Math in a line"),
            Entry(syntax: "$$\n\\frac{a}{b}\n$$", meaning: "Math on its own line"),
        ]),
    ]

    var body: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: 20) {
                ForEach(Self.sections) { section in
                    VStack(alignment: .leading, spacing: 10) {
                        Text(section.title)
                            .font(.headline)
                            .accessibilityAddTraits(.isHeader)
                        ForEach(section.entries) { entry in
                            HStack(alignment: .firstTextBaseline, spacing: 16) {
                                Text(entry.syntax)
                                    .font(.system(.body, design: .monospaced))
                                    .textSelection(.enabled)
                                    .frame(width: 220, alignment: .leading)
                                VStack(alignment: .leading, spacing: 2) {
                                    Text(entry.meaning)
                                    if let shortcut = entry.shortcut {
                                        Text(shortcut)
                                            .font(.caption)
                                            .foregroundStyle(.secondary)
                                    }
                                }
                                Spacer(minLength: 0)
                            }
                            .accessibilityElement(children: .combine)
                        }
                    }
                }
            }
            .padding(24)
            .frame(maxWidth: .infinity, alignment: .leading)
        }
        .frame(minWidth: 420, minHeight: 360)
    }
}

/// Puts the cheat sheet in the Help menu, in place of the system's help book,
/// which Genko doesn't have.
struct GenkoHelpCommands: Commands {
    var body: some Commands {
        CommandGroup(replacing: .help) {
            Button("Markdown Cheat Sheet") { CheatSheet.show() }
                .keyboardShortcut("?", modifiers: .command)
        }
    }
}
