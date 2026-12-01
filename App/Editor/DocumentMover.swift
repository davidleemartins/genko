import AppKit
import ObjectiveC

/// Moves a document to a folder the user picks in an open panel.
///
/// Genko uses this instead of the system Move To panel, which fails on David's
/// Mac with "The operation couldn't be completed. (com.apple.ViewBridge.error
/// error 14.)". File → Open's panel works there, so this uses the same kind of
/// panel, shown on its own rather than as a sheet.
enum DocumentMover {
    private static var replacedClasses: Set<ObjectIdentifier> = []

    /// Points File → Move To… at `chooseFolder` for `documentClass`, wherever the
    /// command comes from: the editor, the preview or the window itself.
    static func replaceMoveTo(in documentClass: AnyClass = NSDocument.self) {
        let key = ObjectIdentifier(documentClass)
        guard !replacedClasses.contains(key),
              let method = class_getInstanceMethod(documentClass, #selector(NSDocument.moveDocument(_:)))
        else { return }
        let block: @convention(block) (NSDocument, Any?) -> Void = { document, sender in
            chooseFolder(for: document, sender: sender)
        }
        method_setImplementation(method, imp_implementationWithBlock(block))
        replacedClasses.insert(key)
    }

    static func chooseFolder(for document: NSDocument, sender: Any?) {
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
        panel.title = "Move \u{201C}\(fileURL.lastPathComponent)\u{201D}"
        panel.message = "Choose a folder to move \u{201C}\(fileURL.lastPathComponent)\u{201D} to."
        panel.directoryURL = fileURL.deletingLastPathComponent()
        panel.begin { response in
            guard response == .OK, let folder = panel.url else { return }
            move(document, from: fileURL, toFolder: folder)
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
