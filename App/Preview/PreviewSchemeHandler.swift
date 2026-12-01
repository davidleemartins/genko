import Foundation
import UniformTypeIdentifiers
import WebKit

/// Serves the preview's files under the `genko:` scheme.
///
/// - `genko://app/Preview/…` and `genko://app/KaTeX/…` come from the app bundle.
/// - `genko://doc/<folder>/.genko-preview.html` is the preview page, placed in
///   the document's folder so relative image paths resolve against it.
/// - Other `genko://doc/…` paths are local images. Only image files are served.
final class PreviewSchemeHandler: NSObject, WKURLSchemeHandler {
    static let scheme = "genko"
    static let pageName = ".genko-preview.html"

    /// The page's address for a document in `folder`, or for an unsaved document.
    static func pageURL(folder: URL?) -> URL {
        var components = URLComponents()
        components.scheme = scheme
        components.host = "doc"
        let folderPath = folder.map { $0.standardizedFileURL.path } ?? ""
        components.path = (folderPath.hasSuffix("/") ? folderPath : folderPath + "/") + pageName
        return components.url ?? URL(string: "genko://doc/\(pageName)")!
    }

    private static let imageExtensions: Set<String> = [
        "png", "jpg", "jpeg", "gif", "webp", "svg", "bmp", "tif", "tiff", "heic", "heif", "avif", "ico",
    ]
    private static let bundleFolders: Set<String> = ["Preview", "KaTeX"]

    func webView(_ webView: WKWebView, start task: WKURLSchemeTask) {
        guard let url = task.request.url else {
            task.didFailWithError(URLError(.badURL))
            return
        }
        switch url.host {
        case "app":
            serveBundleFile(url, task: task)
        case "doc":
            if url.lastPathComponent == Self.pageName {
                serveBundleFile(URL(string: "genko://app/Preview/preview.html")!, task: task, responseURL: url)
            } else {
                serveImage(url, task: task)
            }
        default:
            task.didFailWithError(URLError(.unsupportedURL))
        }
    }

    func webView(_ webView: WKWebView, stop task: WKURLSchemeTask) {}

    private func serveBundleFile(_ url: URL, task: WKURLSchemeTask, responseURL: URL? = nil) {
        let parts = url.path.split(separator: "/").map(String.init)
        guard let resources = Bundle.main.resourceURL,
              let first = parts.first, Self.bundleFolders.contains(first),
              !parts.contains("..") else {
            task.didFailWithError(URLError(.fileDoesNotExist))
            return
        }
        let file = parts.reduce(resources) { $0.appendingPathComponent($1) }
        respond(with: file, to: task, url: responseURL ?? url)
    }

    private func serveImage(_ url: URL, task: WKURLSchemeTask) {
        let file = URL(fileURLWithPath: url.path).standardizedFileURL
        guard Self.imageExtensions.contains(file.pathExtension.lowercased()) else {
            task.didFailWithError(URLError(.noPermissionsToReadFile))
            return
        }
        respond(with: file, to: task, url: url)
    }

    private func respond(with file: URL, to task: WKURLSchemeTask, url: URL) {
        guard let data = try? Data(contentsOf: file) else {
            task.didFailWithError(URLError(.fileDoesNotExist))
            return
        }
        let mimeType = Self.mimeType(for: file)
        let response = URLResponse(
            url: url,
            mimeType: mimeType,
            expectedContentLength: data.count,
            textEncodingName: mimeType.hasPrefix("text/") || mimeType.hasSuffix("javascript") ? "utf-8" : nil
        )
        task.didReceive(response)
        task.didReceive(data)
        task.didFinish()
    }

    static func mimeType(for file: URL) -> String {
        switch file.pathExtension.lowercased() {
        case "html": return "text/html"
        case "css": return "text/css"
        case "js": return "text/javascript"
        case "woff2": return "font/woff2"
        case "woff": return "font/woff"
        case "ttf": return "font/ttf"
        case "svg": return "image/svg+xml"
        default:
            return UTType(filenameExtension: file.pathExtension)?.preferredMIMEType ?? "application/octet-stream"
        }
    }
}
