import AppKit

/// Handles launch options used by Genko's UI tests.
final class AppDelegate: NSObject, NSApplicationDelegate {
    /// A file to open at launch, given by the UI tests.
    private var launchFile: URL? {
        ProcessInfo.processInfo.environment["GENKO_OPEN_FILE"].map { URL(fileURLWithPath: $0) }
    }

    func applicationShouldOpenUntitledFile(_ sender: NSApplication) -> Bool {
        launchFile == nil
    }

    func applicationWillFinishLaunching(_ notification: Notification) {
        // File → Move To… uses Genko's folder chooser, not the system Move panel.
        DocumentMover.replaceMoveTo()
        NotificationCenter.default.addObserver(forName: NSWindow.didBecomeMainNotification, object: nil, queue: .main) { note in
            // In case SwiftUI's document class has its own Move To.
            if let document = (note.object as? NSWindow)?.windowController?.document as? NSDocument {
                DocumentMover.replaceMoveTo(in: type(of: document))
            }
        }
    }

    func applicationDidFinishLaunching(_ notification: Notification) {
        guard let url = launchFile else { return }
        NSDocumentController.shared.openDocument(withContentsOf: url, display: true) { _, _, error in
            if let error {
                NSLog("Genko couldn't open %@: %@", url.path, error.localizedDescription)
            }
        }
    }
}
