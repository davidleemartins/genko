import AppKit
import GenkoCore
import UniformTypeIdentifiers

/// File → Export, File → Print and Edit → Copy as HTML / Rich Text for one
/// document window.
@MainActor
final class DocumentExporter: ObservableObject {
    /// The document's whole text.
    var text: () -> String = { "" }
    /// The editor's selected text, or nil when nothing is selected.
    var selectedText: () -> String? = { nil }
    /// The document's window, for sheets.
    var window: () -> NSWindow? = { nil }
    /// The saved file, or nil for an untitled document.
    var fileURL: URL?

    /// The renderer of the export that's running, kept alive until it ends.
    private var renderer: ExportRenderer?

    private var folder: URL? { fileURL?.deletingLastPathComponent() }

    private var documentName: String {
        if let fileURL { return fileURL.lastPathComponent }
        let title = window()?.title ?? ""
        return title.isEmpty ? "Untitled" : title
    }

    // MARK: Export

    /// Asks where to save, then writes the document in `format`.
    func export(_ format: ExportFormat) {
        guard let window = window(), renderer == nil else { return }
        let panel = NSSavePanel()
        panel.title = "Export as \(Self.formatName(format))"
        panel.message = format.panelMessage
        panel.prompt = "Export"
        panel.nameFieldStringValue = format.fileName(for: documentName)
        panel.allowedContentTypes = [Self.contentType(for: format)]
        panel.canCreateDirectories = true
        panel.isExtensionHidden = false
        if let folder { panel.directoryURL = folder }
        panel.beginSheetModal(for: window) { [weak self] response in
            guard response == .OK, let url = panel.url, let self else { return }
            // Let the panel's sheet finish closing before another sheet can appear.
            DispatchQueue.main.async {
                Task { @MainActor in await self.write(format, to: url, window: window) }
            }
        }
    }

    private func write(_ format: ExportFormat, to url: URL, window: NSWindow) async {
        let markdown = text()
        do {
            switch format {
            case .html:
                let data = try await standaloneHTML(for: markdown)
                try data.write(to: url, options: .atomic)
            case .pdf:
                try await writePDF(for: markdown, to: url, window: window)
            case .docx, .rtf, .odt:
                let data = try Self.richTextData(for: markdown, folder: folder, format: format)
                try data.write(to: url, options: .atomic)
            }
        } catch {
            NSLog("Genko export to %@ failed: %@", url.path, error.localizedDescription)
            show(error, exporting: format, in: window)
        }
    }

    private func show(_ error: Error, exporting format: ExportFormat, in window: NSWindow) {
        let alert = NSAlert()
        alert.messageText = "The document couldn't be exported as \(Self.formatName(format))."
        alert.informativeText = error.localizedDescription
        alert.beginSheetModal(for: window, completionHandler: nil)
    }

    /// The standalone web page: the laid-out document with Genko's styles, and
    /// KaTeX's styles and fonts built in when the document has math.
    func standaloneHTML(for markdown: String) async throws -> Data {
        let body = try await withRenderer { try await $0.render(markdown) }
        var css = Self.bundleText("Preview/preview.css")
        if ExportHTML.containsMath(markdown) {
            let katex = Self.bundleText("KaTeX/katex.min.css")
            css = ExportHTML.inlineFonts(in: katex) { name in Self.bundleData("KaTeX/fonts/" + name) } + "\n" + css
        }
        let title = (documentName as NSString).deletingPathExtension
        return Data(ExportHTML.standalonePage(title: title, body: body, css: css).utf8)
    }

    func writePDF(for markdown: String, to url: URL, window: NSWindow) async throws {
        try await withRenderer { renderer in
            try await renderer.render(markdown)
            let printInfo = Self.printInfo()
            printInfo.jobDisposition = .save
            printInfo.dictionary()[NSPrintInfo.AttributeKey.jobSavingURL] = url
            let operation = renderer.printOperation(with: printInfo)
            operation.showsPrintPanel = false
            operation.showsProgressPanel = false
            operation.jobTitle = (documentName as NSString).deletingPathExtension
            _ = await PrintRunner.run(operation, for: window)
        }
        guard FileManager.default.fileExists(atPath: url.path) else {
            throw CocoaError(.fileWriteUnknown)
        }
    }

    // MARK: Print

    /// File → Print…: the rendered document, through the print panel.
    func print() {
        guard let window = window(), renderer == nil else { return }
        let markdown = text()
        Task { @MainActor in
            do {
                try await withRenderer { renderer in
                    try await renderer.render(markdown)
                    let operation = renderer.printOperation(with: Self.printInfo())
                    operation.showsPrintPanel = true
                    operation.showsProgressPanel = true
                    operation.jobTitle = (self.documentName as NSString).deletingPathExtension
                    _ = await PrintRunner.run(operation, for: window)
                }
            } catch {
                let alert = NSAlert()
                alert.messageText = "The document couldn't be printed."
                alert.informativeText = error.localizedDescription
                alert.beginSheetModal(for: window, completionHandler: nil)
            }
        }
    }

    /// The shared print settings, with pages split top to bottom and the width fitted.
    private static func printInfo() -> NSPrintInfo {
        let info = (NSPrintInfo.shared.copy() as? NSPrintInfo) ?? NSPrintInfo()
        info.horizontalPagination = .fit
        info.verticalPagination = .automatic
        info.isHorizontallyCentered = false
        info.isVerticallyCentered = false
        let margin: CGFloat = 54
        info.topMargin = margin
        info.bottomMargin = margin
        info.leftMargin = margin
        info.rightMargin = margin
        return info
    }

    // MARK: Copy

    /// Edit → Copy as HTML: the selection, or the whole document, as HTML source.
    func copyAsHTML() {
        let html = ExportHTML.fragment(for: selectedText() ?? text())
        let pasteboard = NSPasteboard.general
        pasteboard.clearContents()
        pasteboard.setString(html, forType: .string)
    }

    /// Edit → Copy as Rich Text: the selection, or the whole document, formatted.
    func copyAsRichText() {
        let markdown = selectedText() ?? text()
        guard let attributed = Self.attributedString(for: markdown, folder: folder) else { return }
        let pasteboard = NSPasteboard.general
        pasteboard.clearContents()
        let range = NSRange(location: 0, length: attributed.length)
        if let rtf = try? attributed.data(from: range, documentAttributes: [.documentType: NSAttributedString.DocumentType.rtf]) {
            pasteboard.setData(rtf, forType: .rtf)
        }
        pasteboard.setString(ExportHTML.fragment(for: markdown), forType: .html)
        pasteboard.setString(attributed.string, forType: .string)
    }

    // MARK: Helpers

    private func withRenderer<T>(_ body: (ExportRenderer) async throws -> T) async throws -> T {
        let renderer = ExportRenderer(folder: folder)
        self.renderer = renderer
        defer {
            renderer.close()
            self.renderer = nil
        }
        return try await body(renderer)
    }

    /// The document converted by the system's HTML reader, which Word, RTF,
    /// OpenDocument and Copy as Rich Text all start from.
    static func attributedString(for markdown: String, folder: URL?) -> NSAttributedString? {
        let html = RichTextHTML.page(for: markdown)
        var options: [NSAttributedString.DocumentReadingOptionKey: Any] = [
            .documentType: NSAttributedString.DocumentType.html,
            .characterEncoding: String.Encoding.utf8.rawValue,
        ]
        if let folder {
            options[NSAttributedString.DocumentReadingOptionKey(rawValue: "BaseURL")] = folder
        }
        return try? NSAttributedString(data: Data(html.utf8), options: options, documentAttributes: nil)
    }

    static func richTextData(for markdown: String, folder: URL?, format: ExportFormat) throws -> Data {
        guard let attributed = attributedString(for: markdown, folder: folder) else {
            throw CocoaError(.fileWriteUnknown)
        }
        let type: NSAttributedString.DocumentType
        switch format {
        case .docx: type = .officeOpenXML
        case .odt: type = .openDocument
        default: type = .rtf
        }
        return try attributed.data(
            from: NSRange(location: 0, length: attributed.length),
            documentAttributes: [.documentType: type]
        )
    }

    static func contentType(for format: ExportFormat) -> UTType {
        switch format {
        case .html: return .html
        case .pdf: return .pdf
        case .rtf: return .rtf
        case .docx: return UTType("org.openxmlformats.wordprocessingml.document") ?? UTType(filenameExtension: "docx") ?? .data
        case .odt: return UTType("org.oasis-open.opendocument.text") ?? UTType(filenameExtension: "odt") ?? .data
        }
    }

    static func formatName(_ format: ExportFormat) -> String {
        switch format {
        case .html: return "HTML"
        case .pdf: return "PDF"
        case .docx: return "Word"
        case .rtf: return "Rich Text"
        case .odt: return "OpenDocument Text"
        }
    }

    private static func bundleText(_ path: String) -> String {
        bundleData(path).flatMap { String(data: $0, encoding: .utf8) } ?? ""
    }

    private static func bundleData(_ path: String) -> Data? {
        guard let resources = Bundle.main.resourceURL else { return nil }
        return try? Data(contentsOf: resources.appendingPathComponent(path))
    }
}
