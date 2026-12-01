import XCTest
import AppKit
import WebKit
@testable import Genko

final class PreviewTests: XCTestCase {
    private var preview: PreviewController!
    private var window: NSWindow!

    override func setUp() {
        super.setUp()
        Preferences.registerDefaults()
        preview = PreviewController()
        window = NSWindow(contentRect: NSRect(x: 0, y: 0, width: 700, height: 600), styleMask: [.titled, .resizable], backing: .buffered, defer: false)
        window.contentView = preview.webView
        window.orderFront(nil)
    }

    override func tearDown() {
        window.orderOut(nil)
        window.contentView = nil
        window = nil
        preview = nil
        super.tearDown()
    }

    /// Runs `script` in the page until it returns true, or fails after `timeout`.
    private func waitFor(_ script: String, timeout: TimeInterval = 10, _ message: String, file: StaticString = #filePath, line: UInt = #line) {
        let deadline = Date().addingTimeInterval(timeout)
        while Date() < deadline {
            var result: Bool?
            preview.webView.evaluateJavaScript("Boolean(\(script))") { value, _ in
                result = (value as? Bool) ?? false
            }
            let step = Date().addingTimeInterval(0.1)
            while result == nil && Date() < step.addingTimeInterval(2) {
                RunLoop.main.run(until: Date().addingTimeInterval(0.02))
            }
            if result == true { return }
            RunLoop.main.run(until: step)
        }
        XCTFail(message, file: file, line: line)
    }

    private func show(_ markdown: String, folder: URL? = nil) {
        preview.setFolder(folder)
        preview.isActive = true
        preview.textDidChange(markdown)
    }

    func testPageURLSitsInTheDocumentFolder() {
        let url = PreviewSchemeHandler.pageURL(folder: URL(fileURLWithPath: "/Users/someone/My Notes"))
        XCTAssertEqual(url.scheme, "genko")
        XCTAssertEqual(url.host, "doc")
        XCTAssertEqual(url.path, "/Users/someone/My Notes/.genko-preview.html")
        let image = URL(string: "pictures/a%20b.png", relativeTo: url)!.absoluteURL
        XCTAssertEqual(image.path, "/Users/someone/My Notes/pictures/a b.png")
    }

    func testResourcesAreInTheBundle() throws {
        let resources = try XCTUnwrap(Bundle.main.resourceURL)
        for path in ["Preview/preview.html", "Preview/preview.css", "Preview/preview.js", "KaTeX/katex.min.js", "KaTeX/katex.min.css", "KaTeX/fonts/KaTeX_Main-Regular.woff2", "KaTeX/fonts/OFL.txt"] {
            XCTAssertTrue(FileManager.default.fileExists(atPath: resources.appendingPathComponent(path).path), "\(path) is missing")
        }
    }

    func testShowsRenderedMarkdown() {
        show("# Title\n\nSome *words*.\n")
        waitFor("document.querySelector('#content h1') && document.querySelector('#content h1').textContent === 'Title'", "The heading didn't render")
        waitFor("document.querySelector('#content em') !== null", "Emphasis didn't render")
        waitFor("document.querySelector('#content h1').getAttribute('data-sourcepos') === '1:1-1:7'", "Source positions are missing")
    }

    func testUpdatesWithoutReloading() {
        show("# One\n")
        waitFor("document.querySelector('#content h1') && document.querySelector('#content h1').textContent === 'One'", "The first text didn't render")
        preview.webView.evaluateJavaScript("window.genkoMarker = 42", completionHandler: nil)
        preview.textDidChange("# One\n\nTwo\n")
        waitFor("document.querySelectorAll('#content > *').length === 2", "The update didn't arrive")
        waitFor("window.genkoMarker === 42", "The page reloaded instead of updating")
    }

    func testRendersMath() {
        show("Inline $x^2$ here.\n\n$$\n\\frac{a}{b}\n$$\n")
        waitFor("document.querySelectorAll('#content .katex').length === 2", "KaTeX didn't render both formulas")
        waitFor("document.querySelector('#content .katex-display') !== null", "Display math isn't shown as a block")
        waitFor("Array.from(document.fonts).some(function (f) { return f.family.indexOf('KaTeX_Main') >= 0 && f.status === 'loaded' })", "KaTeX's fonts didn't load")
    }

    func testLoadsImagesFromTheDocumentFolder() throws {
        let folder = FileManager.default.temporaryDirectory.appendingPathComponent("genko-preview-\(UUID().uuidString)")
        try FileManager.default.createDirectory(at: folder, withIntermediateDirectories: true)
        defer { try? FileManager.default.removeItem(at: folder) }
        let root = URL(fileURLWithPath: #filePath).deletingLastPathComponent().deletingLastPathComponent().deletingLastPathComponent()
        try FileManager.default.copyItem(
            at: root.appendingPathComponent("TestFixtures/horizon.png"),
            to: folder.appendingPathComponent("horizon.png")
        )
        show("![Horizon](horizon.png)\n", folder: folder)
        waitFor("document.querySelector('#content img') && document.querySelector('#content img').complete && document.querySelector('#content img').naturalWidth === 480", "The local image didn't load")
    }

    func testThemeReachesThePage() {
        show("Text\n")
        waitFor("document.querySelector('#content p') !== null", "The text didn't render")
        preview.setTheme(.sepia)
        waitFor("document.documentElement.getAttribute('data-theme') === 'sepia'", "The theme didn't reach the page")
    }

    func testRawHTMLIsLeftOut() {
        show("<script>window.genkoRan = true</script>\n\nAfter\n")
        waitFor("document.querySelector('#content p') !== null", "The text didn't render")
        waitFor("window.genkoRan === undefined && document.querySelector('#content script') === null", "Raw HTML got through")
    }
}
