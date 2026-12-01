import AppKit
import GenkoCore
import WebKit

/// Lays a document out in an off-screen copy of the preview page, for HTML and
/// PDF export and for printing. It always uses the light theme, since paper is white.
@MainActor
final class ExportRenderer: NSObject, WKNavigationDelegate {
    enum Failure: LocalizedError {
        case pageDidNotLoad(String)
        case noContent

        var errorDescription: String? {
            switch self {
            case .pageDidNotLoad(let reason): return "Genko couldn't lay out the document. \(reason)"
            case .noContent: return "Genko couldn't lay out the document."
            }
        }
    }

    let webView: WKWebView
    /// Printing draws the web view, which needs a window to draw in.
    private let host: NSWindow
    private var loaded: CheckedContinuation<Void, Error>?

    /// `folder` is where relative picture paths load from.
    init(folder: URL?) {
        let configuration = WKWebViewConfiguration()
        configuration.setURLSchemeHandler(PreviewSchemeHandler(), forURLScheme: PreviewSchemeHandler.scheme)
        let paper = NSPrintInfo.shared.paperSize
        webView = WKWebView(frame: NSRect(x: 0, y: 0, width: max(paper.width, 600), height: max(paper.height, 800)), configuration: configuration)
        host = NSWindow(contentRect: webView.frame, styleMask: [.borderless], backing: .buffered, defer: false)
        super.init()
        host.isReleasedWhenClosed = false
        host.contentView = webView
        webView.navigationDelegate = self
        webView.load(URLRequest(url: PreviewSchemeHandler.pageURL(folder: folder)))
    }

    /// Closes the off-screen window. Call when the export is done.
    func close() {
        webView.navigationDelegate = nil
        host.contentView = nil
        host.close()
    }

    /// Shows `markdown` in the page and waits until math, fonts and pictures are
    /// ready. Returns the laid-out HTML of the document's content.
    @discardableResult
    func render(_ markdown: String) async throws -> String {
        if webView.isLoading {
            try await withCheckedThrowingContinuation { loaded = $0 }
        }
        let script = """
        if (!window.genko) { return null; }
        genko.setTheme("light");
        genko.update(html);
        var waits = Array.prototype.filter.call(document.images, function (image) { return !image.complete; })
          .map(function (image) { return new Promise(function (done) { image.onload = image.onerror = done; }); });
        await Promise.all(waits);
        if (document.fonts && document.fonts.ready) { await document.fonts.ready; }
        return document.getElementById("content").innerHTML;
        """
        let result = try await webView.callAsyncJavaScript(
            script,
            arguments: ["html": ExportHTML.fragment(for: markdown)],
            in: nil,
            contentWorld: .page
        )
        guard let html = result as? String else { throw Failure.noContent }
        return html
    }

    /// A print operation for the laid-out page, split into pages by `printInfo`.
    func printOperation(with printInfo: NSPrintInfo) -> NSPrintOperation {
        let operation = webView.printOperation(with: printInfo)
        // Without a frame, WebKit's print view can come out blank.
        operation.view?.frame = webView.bounds
        return operation
    }

    // MARK: WKNavigationDelegate

    func webView(_ webView: WKWebView, didFinish navigation: WKNavigation!) {
        loaded?.resume()
        loaded = nil
    }

    func webView(_ webView: WKWebView, didFail navigation: WKNavigation!, withError error: Error) {
        loaded?.resume(throwing: Failure.pageDidNotLoad(error.localizedDescription))
        loaded = nil
    }

    func webView(_ webView: WKWebView, didFailProvisionalNavigation navigation: WKNavigation!, withError error: Error) {
        loaded?.resume(throwing: Failure.pageDidNotLoad(error.localizedDescription))
        loaded = nil
    }

    func webView(
        _ webView: WKWebView,
        decidePolicyFor action: WKNavigationAction,
        decisionHandler: @escaping (WKNavigationActionPolicy) -> Void
    ) {
        decisionHandler(action.request.url?.scheme == PreviewSchemeHandler.scheme ? .allow : .cancel)
    }
}

/// Runs a print operation as a sheet on `window` and waits for it to finish.
@MainActor
enum PrintRunner {
    /// Returns whether the operation ran (false if it was cancelled).
    static func run(_ operation: NSPrintOperation, for window: NSWindow) async -> Bool {
        await withCheckedContinuation { continuation in
            let delegate = Delegate(continuation)
            operation.runModal(
                for: window,
                delegate: delegate,
                didRun: #selector(Delegate.printOperationDidRun(_:success:contextInfo:)),
                contextInfo: Unmanaged.passRetained(delegate).toOpaque()
            )
        }
    }

    private final class Delegate: NSObject {
        let continuation: CheckedContinuation<Bool, Never>

        init(_ continuation: CheckedContinuation<Bool, Never>) {
            self.continuation = continuation
        }

        @objc func printOperationDidRun(_ operation: NSPrintOperation, success: Bool, contextInfo: UnsafeMutableRawPointer?) {
            if let contextInfo {
                Unmanaged<Delegate>.fromOpaque(contextInfo).release()
            }
            continuation.resume(returning: success)
        }
    }
}
