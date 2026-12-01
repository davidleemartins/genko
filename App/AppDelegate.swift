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

    func applicationDidFinishLaunching(_ notification: Notification) {
        guard let url = launchFile else { return }
        NSDocumentController.shared.openDocument(withContentsOf: url, display: true) { _, _, error in
            if let error {
                NSLog("Genko couldn't open %@: %@", url.path, error.localizedDescription)
            }
        }
    }
}
