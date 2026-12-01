import SwiftUI

/// Formatting buttons in the window's toolbar. Each sends the same action as its
/// Format menu item to the focused editor. The toolbar can be customized from
/// View → Customize Toolbar….
struct FormatToolbar: CustomizableToolbarContent {
    @Binding var showTableSheet: Bool

    var body: some CustomizableToolbarContent {
        ToolbarItem(id: "heading") {
            Menu {
                Button("Heading 1") { sendFormat(#selector(GenkoTextView.formatHeading1(_:))) }
                Button("Heading 2") { sendFormat(#selector(GenkoTextView.formatHeading2(_:))) }
                Button("Heading 3") { sendFormat(#selector(GenkoTextView.formatHeading3(_:))) }
                Button("Heading 4") { sendFormat(#selector(GenkoTextView.formatHeading4(_:))) }
                Button("Heading 5") { sendFormat(#selector(GenkoTextView.formatHeading5(_:))) }
                Button("Heading 6") { sendFormat(#selector(GenkoTextView.formatHeading6(_:))) }
            } label: {
                Label("Heading", systemImage: "textformat.size")
            }
            .help("Heading")
            .accessibilityLabel("Heading")
            .accessibilityHint("Turns the line into a heading of the level you pick")
        }

        item("bold", "Bold", "bold", #selector(GenkoTextView.formatBold(_:)))
        item("italic", "Italic", "italic", #selector(GenkoTextView.formatItalic(_:)))
        item("strikethrough", "Strikethrough", "strikethrough", #selector(GenkoTextView.formatStrikethrough(_:)))
        item("link", "Link", "link", #selector(GenkoTextView.formatLink(_:)))
        item("code", "Inline Code", "chevron.left.forwardslash.chevron.right", #selector(GenkoTextView.formatInlineCode(_:)))
        item("quote", "Block Quote", "text.quote", #selector(GenkoTextView.formatQuote(_:)))
        item("bullets", "Bulleted List", "list.bullet", #selector(GenkoTextView.formatBulletedList(_:)))
        item("numbers", "Numbered List", "list.number", #selector(GenkoTextView.formatNumberedList(_:)))

        ToolbarItem(id: "table") {
            Button {
                showTableSheet = true
            } label: {
                Label("Insert Table", systemImage: "tablecells")
            }
            .help("Insert Table…")
        }
    }

    private func item(_ id: String, _ title: String, _ symbol: String, _ action: Selector) -> some CustomizableToolbarContent {
        ToolbarItem(id: id) {
            Button {
                sendFormat(action)
            } label: {
                Label(title, systemImage: symbol)
            }
            .help(title)
        }
    }
}
