import SwiftUI

/// Formatting buttons in the window's toolbar. Each sends the same action as its
/// Format menu item to the focused editor.
struct FormatToolbar: ToolbarContent {
    @Binding var showTableSheet: Bool

    var body: some ToolbarContent {
        ToolbarItemGroup(placement: .automatic) {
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

            button("Bold", "bold", #selector(GenkoTextView.formatBold(_:)))
            button("Italic", "italic", #selector(GenkoTextView.formatItalic(_:)))
            button("Strikethrough", "strikethrough", #selector(GenkoTextView.formatStrikethrough(_:)))
            button("Link", "link", #selector(GenkoTextView.formatLink(_:)))
            button("Inline Code", "chevron.left.forwardslash.chevron.right", #selector(GenkoTextView.formatInlineCode(_:)))
            button("Block Quote", "text.quote", #selector(GenkoTextView.formatQuote(_:)))
            button("Bulleted List", "list.bullet", #selector(GenkoTextView.formatBulletedList(_:)))
            button("Numbered List", "list.number", #selector(GenkoTextView.formatNumberedList(_:)))

            Button {
                showTableSheet = true
            } label: {
                Label("Insert Table", systemImage: "tablecells")
            }
            .help("Insert Table…")
        }
    }

    private func button(_ title: String, _ symbol: String, _ action: Selector) -> some View {
        Button {
            sendFormat(action)
        } label: {
            Label(title, systemImage: symbol)
        }
        .help(title)
    }
}
