import SwiftUI

/// Wraps ``GenkoTextView`` for SwiftUI.
struct MarkdownEditor: NSViewRepresentable {
    let document: MarkdownDocument
    let controller: EditorController
    let palette: EditorPalette

    @Environment(\.undoManager) private var undoManager

    func makeNSView(context: Context) -> NSScrollView {
        let (scrollView, textView) = GenkoTextView.makeScrollable()
        controller.undoManager = undoManager
        controller.attach(textView)
        controller.setPalette(palette)
        controller.load(document)
        DispatchQueue.main.async {
            textView.window?.makeFirstResponder(textView)
        }
        return scrollView
    }

    func updateNSView(_ scrollView: NSScrollView, context: Context) {
        controller.undoManager = undoManager
        controller.setPalette(palette)
        if controller.document !== document {
            // Revert hands the window a fresh document.
            controller.load(document)
        }
    }
}
