import SwiftUI

@main
struct GenkoApp: App {
    @NSApplicationDelegateAdaptor(AppDelegate.self) private var appDelegate

    init() {
        Preferences.registerDefaults()
    }

    var body: some Scene {
        DocumentGroup(newDocument: { MarkdownDocument() }) { file in
            EditorView(document: file.document)
        }
        .defaultSize(width: 1000, height: 720)
        .commands {
            TextEditingCommands()
            FormatCommands()
            GenkoViewCommands()
        }
    }
}
