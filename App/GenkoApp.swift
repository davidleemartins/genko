import SwiftUI

@main
struct GenkoApp: App {
    var body: some Scene {
        DocumentGroup(newDocument: MarkdownDocument()) { file in
            EditorView(text: file.$document.text)
        }
    }
}
