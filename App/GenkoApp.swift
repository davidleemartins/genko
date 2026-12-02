import GenkoCore
import SwiftUI

@main
struct GenkoApp: App {
    @NSApplicationDelegateAdaptor(AppDelegate.self) private var appDelegate

    init() {
        Preferences.registerDefaults()
        // Set up the Markdown parser's extensions on the main thread, before any
        // background styling or preview rendering uses them.
        _ = MarkdownHTMLRenderer.render("")
    }

    var body: some Scene {
        DocumentGroup(newDocument: { MarkdownDocument() }) { file in
            EditorView(document: file.document, fileURL: file.fileURL)
        }
        .defaultSize(width: 1000, height: 720)
        .commands {
            TextEditingCommands()
            FormatCommands()
            GenkoViewCommands()
            ExportCommands()
            ToolbarCommands()
            GenkoHelpCommands()
            GenkoAboutCommands()
        }

        Settings {
            SettingsView()
        }
    }
}
