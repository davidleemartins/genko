import SwiftUI

@main
struct GenkoApp: App {
    init() {
        Preferences.registerDefaults()
    }

    var body: some Scene {
        DocumentGroup(newDocument: { MarkdownDocument() }) { file in
            EditorView(document: file.document)
        }
        .commands {
            TextEditingCommands()
            FormatCommands()
            GenkoViewCommands()
        }
    }
}
