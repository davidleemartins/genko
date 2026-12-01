import AppKit

/// Moves a document to a folder the user picks in an open panel.
///
/// Genko uses this instead of the system Move To panel, which can fail to
/// open with "Cannot display the move panel" (ViewBridge error 14).
enum DocumentMover {
    static func chooseFolder(for document: NSDocument, window: NSWindow?, sender: Any?) {
        guard let fileURL = document.fileURL else {
            // A document that was never saved has nothing to move yet.
            document.saveAs(sender)
            return
        }

        let panel = NSOpenPanel()
        panel.canChooseDirectories = true
        panel.canChooseFiles = false
        panel.allowsMultipleSelection = false
        panel.canCreateDirectories = true
        panel.prompt = "Move"
        panel.message = "Choose a folder to move \u{201C}\(fileURL.lastPathComponent)\u{201D} to."
        panel.directoryURL = fileURL.deletingLastPathComponent()

        let finish: (NSApplication.ModalResponse) -> Void = { response in
            guard response == .OK, let folder = panel.url else { return }
            move(document, from: fileURL, toFolder: folder)
        }
        if let window {
            panel.beginSheetModal(for: window, completionHandler: finish)
        } else {
            finish(panel.runModal())
        }
    }

    static func move(_ document: NSDocument, from fileURL: URL, toFolder folder: URL) {
        let destination = folder.appendingPathComponent(fileURL.lastPathComponent)
        guard destination.standardizedFileURL != fileURL.standardizedFileURL else { return }
        document.move(to: destination) { error in
            if let error { document.presentError(error) }
        }
    }
}
