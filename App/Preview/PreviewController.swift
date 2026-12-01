import AppKit
import Combine
import GenkoCore
import WebKit

/// Runs one document's live preview: a web view that shows the rendered
/// Markdown, kept up to date without reloading and scrolled in step with the editor.
final class PreviewController: NSObject, ObservableObject, WKNavigationDelegate, WKScriptMessageHandler, NSWindowDelegate {
    /// How long typing has to pause before the preview updates.
    static let renderDelay: TimeInterval = 0.3
    static let messageName = "genko"

    let webView: WKWebView

    /// Set while the preview is on screen. A hidden preview doesn't render.
    var isActive = false {
        didSet {
            guard isActive != oldValue else { return }
            if isActive { scheduleRender(after: 0) } else { cancelRender() }
        }
    }

    /// Called when someone closes the separate preview window.
    var onWindowClose: (() -> Void)?

    private var isReady = false
    private var hasLoaded = false
    private var folder: URL?
    private var themeName = AppTheme.system.rawValue

    private var latestText = ""
    private var renderedText: String?
    private var shownHTML: String?
    private var renderWork: DispatchWorkItem?
    private var generation = 0
    private let renderQueue = DispatchQueue(label: "com.davidleemartins.genko.preview", qos: .userInitiated)

    private var blocks: [ScrollSync.Block] = []
    private var lineStarts: [Int] = [0]
    /// The editor's top line, 1-based, with a fraction for a partly scrolled line.
    private var topLine: Double = 1
    private var scrollInFlight = false
    private var scrollPending = false

    private var window: NSWindow?

    override init() {
        let configuration = WKWebViewConfiguration()
        configuration.setURLSchemeHandler(PreviewSchemeHandler(), forURLScheme: PreviewSchemeHandler.scheme)
        configuration.suppressesIncrementalRendering = true
        webView = WKWebView(frame: NSRect(x: 0, y: 0, width: 480, height: 600), configuration: configuration)
        super.init()
        configuration.userContentController.add(WeakMessageHandler(self), name: Self.messageName)
        webView.navigationDelegate = self
        webView.allowsMagnification = true
        webView.setAccessibilityIdentifier("preview")
        webView.setAccessibilityLabel("Preview")
    }

    deinit {
        webView.configuration.userContentController.removeScriptMessageHandler(forName: Self.messageName)
        window?.delegate = nil
        window?.close()
    }

    // MARK: Inputs

    /// The folder that relative image paths load from. `nil` for an unsaved document.
    func setFolder(_ folder: URL?) {
        let folder = folder?.standardizedFileURL
        guard !hasLoaded || folder != self.folder else { return }
        self.folder = folder
        loadPage()
    }

    func setTheme(_ theme: AppTheme) {
        themeName = theme.rawValue
        webView.underPageBackgroundColor = theme.palette.background
        if isReady {
            webView.callAsyncJavaScript("genko.setTheme(name);", arguments: ["name": themeName], in: nil, in: .page)
        }
    }

    /// The editor's text changed.
    func textDidChange(_ text: String) {
        latestText = text
        if isActive {
            scheduleRender(after: renderedText == nil ? 0 : Self.renderDelay)
        }
    }

    /// The editor scrolled. `offset` is where its first visible line starts, in
    /// UTF-16 units, and `fraction` how far that line is scrolled past the top.
    func editorDidScroll(offset: Int, fraction: Double) {
        topLine = Double(ScrollSync.line(atUTF16Offset: offset, lineStarts: lineStarts)) + fraction
        syncScroll()
    }

    // MARK: Rendering

    private func loadPage() {
        hasLoaded = true
        isReady = false
        shownHTML = nil
        blocks = []
        webView.load(URLRequest(url: PreviewSchemeHandler.pageURL(folder: folder)))
    }

    private func cancelRender() {
        renderWork?.cancel()
        renderWork = nil
    }

    private func scheduleRender(after delay: TimeInterval) {
        cancelRender()
        let work = DispatchWorkItem { [weak self] in self?.render() }
        renderWork = work
        DispatchQueue.main.asyncAfter(deadline: .now() + delay, execute: work)
    }

    private func render() {
        renderWork = nil
        let text = latestText
        if text == renderedText {
            showRenderedHTML()
            return
        }
        generation += 1
        let started = generation
        renderQueue.async { [weak self] in
            let html = PreviewRenderer.html(for: text)
            let starts = ScrollSync.lineStarts(in: text as NSString)
            DispatchQueue.main.async {
                guard let self, self.generation == started else { return }
                self.renderedText = text
                self.renderedHTML = html
                self.lineStarts = starts
                self.showRenderedHTML()
            }
        }
    }

    private var renderedHTML = ""

    private func showRenderedHTML() {
        guard isReady, renderedHTML != shownHTML else { return }
        shownHTML = renderedHTML
        webView.callAsyncJavaScript("genko.update(html);", arguments: ["html": renderedHTML], in: nil, in: .page)
    }

    // MARK: Scroll sync

    private func syncScroll() {
        guard isReady, !blocks.isEmpty else { return }
        if scrollInFlight {
            scrollPending = true
            return
        }
        scrollInFlight = true
        let y = ScrollSync.offset(forLine: topLine, blocks: blocks)
        webView.callAsyncJavaScript("genko.scrollTo(y);", arguments: ["y": y], in: nil, in: .page) { [weak self] _ in
            guard let self else { return }
            self.scrollInFlight = false
            if self.scrollPending {
                self.scrollPending = false
                self.syncScroll()
            }
        }
    }

    // MARK: Messages from the page

    func userContentController(_ controller: WKUserContentController, didReceive message: WKScriptMessage) {
        guard let body = message.body as? [String: Any] else { return }
        if body["ready"] != nil {
            isReady = true
            setTheme(AppTheme(rawValue: themeName) ?? .system)
            if isActive { render() }
        }
        if let raw = body["blocks"] as? [[Any]] {
            blocks = raw.compactMap { entry in
                guard entry.count == 3,
                      let sourcePos = entry[0] as? String,
                      let lines = ScrollSync.lines(fromSourcePos: sourcePos),
                      let top = (entry[1] as? NSNumber)?.doubleValue,
                      let height = (entry[2] as? NSNumber)?.doubleValue else { return nil }
                return ScrollSync.Block(startLine: lines.start, endLine: lines.end, top: top, height: height)
            }
            syncScroll()
        }
    }

    // MARK: Navigation

    func webView(
        _ webView: WKWebView,
        decidePolicyFor action: WKNavigationAction,
        decisionHandler: @escaping (WKNavigationActionPolicy) -> Void
    ) {
        guard let url = action.request.url else {
            decisionHandler(.cancel)
            return
        }
        if action.navigationType != .linkActivated {
            decisionHandler(url.scheme == PreviewSchemeHandler.scheme ? .allow : .cancel)
            return
        }
        // A click on a link. Jumps within the page stay here, everything else opens elsewhere.
        if url.scheme == PreviewSchemeHandler.scheme {
            if Self.withoutFragment(url) == webView.url.map(Self.withoutFragment) {
                decisionHandler(.allow)
                return
            }
            if url.host == "doc" {
                openLocalFile(URL(fileURLWithPath: url.path))
            }
        } else if let scheme = url.scheme?.lowercased(), ["http", "https", "mailto"].contains(scheme) {
            NSWorkspace.shared.open(url)
        }
        decisionHandler(.cancel)
    }

    func webViewWebContentProcessDidTerminate(_ webView: WKWebView) {
        loadPage()
    }

    private func openLocalFile(_ file: URL) {
        guard FileManager.default.fileExists(atPath: file.path) else { return }
        if ["md", "markdown", "txt"].contains(file.pathExtension.lowercased()) {
            NSDocumentController.shared.openDocument(withContentsOf: file, display: true) { _, _, _ in }
        } else {
            NSWorkspace.shared.activateFileViewerSelecting([file])
        }
    }

    private static func withoutFragment(_ url: URL) -> URL {
        var components = URLComponents(url: url, resolvingAgainstBaseURL: false)
        components?.fragment = nil
        return components?.url ?? url
    }

    // MARK: Separate window

    /// Shows the preview in its own window, next to `editorWindow`.
    func showWindow(title: String, beside editorWindow: NSWindow?) {
        let window = self.window ?? makeWindow()
        window.title = title
        if window.contentView !== webView {
            webView.removeFromSuperview()
            window.contentView = webView
        }
        if !window.isVisible, let editorWindow {
            place(window, beside: editorWindow)
        }
        window.orderFront(nil)
    }

    /// Closes the separate window, if it's open, without reporting it as a user's close.
    func closeWindow() {
        guard let window else { return }
        window.delegate = nil
        window.close()
        if window.contentView === webView {
            window.contentView = nil
        }
        self.window = nil
    }

    var isWindowOpen: Bool { window?.isVisible ?? false }

    private func makeWindow() -> NSWindow {
        let window = NSWindow(
            contentRect: NSRect(x: 0, y: 0, width: 640, height: 720),
            styleMask: [.titled, .closable, .miniaturizable, .resizable],
            backing: .buffered,
            defer: false
        )
        window.isReleasedWhenClosed = false
        window.minSize = NSSize(width: 320, height: 240)
        window.tabbingMode = .disallowed
        window.delegate = self
        window.setAccessibilityIdentifier("preview-window")
        self.window = window
        return window
    }

    private func place(_ window: NSWindow, beside editorWindow: NSWindow) {
        let editorFrame = editorWindow.frame
        let visible = editorWindow.screen?.visibleFrame ?? editorFrame
        var frame = window.frame
        frame.size.height = editorFrame.height
        frame.origin.y = editorFrame.minY
        if editorFrame.maxX + frame.width <= visible.maxX {
            frame.origin.x = editorFrame.maxX
        } else if editorFrame.minX - frame.width >= visible.minX {
            frame.origin.x = editorFrame.minX - frame.width
        } else {
            frame.origin.x = visible.maxX - frame.width
        }
        window.setFrame(frame, display: false)
    }

    func windowWillClose(_ notification: Notification) {
        guard let window = notification.object as? NSWindow, window === self.window else { return }
        window.delegate = nil
        window.contentView = nil
        self.window = nil
        onWindowClose?()
    }
}

/// Holds the preview controller weakly, so the web view's content controller
/// doesn't keep it alive.
private final class WeakMessageHandler: NSObject, WKScriptMessageHandler {
    weak var target: WKScriptMessageHandler?

    init(_ target: WKScriptMessageHandler) {
        self.target = target
    }

    func userContentController(_ controller: WKUserContentController, didReceive message: WKScriptMessage) {
        target?.userContentController(controller, didReceive: message)
    }
}
