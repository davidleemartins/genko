import Foundation

/// The file formats File → Export writes.
public enum ExportFormat: String, CaseIterable, Sendable {
    case html
    case pdf
    case docx
    case rtf
    case odt

    public var fileExtension: String { rawValue }

    /// The Export menu's title for the format.
    public var menuTitle: String {
        switch self {
        case .html: return "HTML…"
        case .pdf: return "PDF…"
        case .docx: return "Word (basic formatting)…"
        case .rtf: return "Rich Text (basic formatting)…"
        case .odt: return "OpenDocument Text (basic formatting)…"
        }
    }

    /// Whether the format goes through the system's rich-text conversion, which
    /// keeps text styles, lists, links and tables but drops pictures and math layout.
    public var isBasicFormatting: Bool {
        switch self {
        case .html, .pdf: return false
        case .docx, .rtf, .odt: return true
        }
    }

    /// The line the save panel shows above its file list.
    public var panelMessage: String {
        switch self {
        case .html: return "Export a web page with Genko's styles built in."
        case .pdf: return "Export a PDF laid out on pages, as Print would."
        case .docx, .rtf, .odt:
            return "Basic formatting: headings, emphasis, lists, links, quotes, code and tables. Pictures are left out, and math is shown as its TeX source."
        }
    }

    /// The exported file's name for a document called `documentName`.
    public func fileName(for documentName: String) -> String {
        var base = documentName
        for known in ["md", "markdown", "txt"] where base.lowercased().hasSuffix("." + known) {
            base = String(base.dropLast(known.count + 1))
            break
        }
        if base.trimmingCharacters(in: .whitespaces).isEmpty { base = "Untitled" }
        return base + "." + fileExtension
    }
}

/// HTML for export and copying.
public enum ExportHTML {
    /// The document as an HTML fragment: cmark-gfm output with raw HTML left
    /// out, no source positions, and math as `<span class="math">` elements
    /// holding the TeX.
    public static func fragment(for markdown: String) -> String {
        let (protected, spans) = MathSpans.protect(markdown)
        let html = MarkdownHTMLRenderer.render(protected, options: [])
        return MathSpans.restore(in: html, spans: spans)
    }

    /// Whether the document has any `$…$` or `$$…$$` math.
    public static func containsMath(_ markdown: String) -> Bool {
        !MathSpans.protect(markdown).spans.isEmpty
    }

    /// A complete web page around `body`, with `css` in a `<style>` element.
    /// `data-theme="system"` lets the page follow the reader's light or dark setting.
    public static func standalonePage(title: String, body: String, css: String) -> String {
        let style = css.replacingOccurrences(of: "</style", with: "<\\/style", options: .caseInsensitive)
        return """
        <!doctype html>
        <html data-theme="system">
        <head>
        <meta charset="utf-8">
        <meta name="viewport" content="width=device-width, initial-scale=1">
        <meta name="generator" content="Genko">
        <title>\(escape(title))</title>
        <style>
        \(style)
        </style>
        </head>
        <body>
        <main id="content">
        \(body)
        </main>
        </body>
        </html>

        """
    }

    /// Escapes text for use in HTML content or a quoted attribute.
    public static func escape(_ text: String) -> String {
        var escaped = ""
        escaped.reserveCapacity(text.count)
        for character in text {
            switch character {
            case "&": escaped += "&amp;"
            case "<": escaped += "&lt;"
            case ">": escaped += "&gt;"
            case "\"": escaped += "&quot;"
            default: escaped.append(character)
            }
        }
        return escaped
    }

    /// Replaces each `@font-face` source list in KaTeX's CSS with the WOFF2 file
    /// as a `data:` URL, so an exported page shows math without the font files.
    /// `font` returns a file's contents by name, such as `KaTeX_Main-Regular.woff2`.
    /// A source whose file can't be read is left as it was.
    public static func inlineFonts(in css: String, font: (String) -> Data?) -> String {
        let pattern = #"src:\s*url\(["']?fonts/([A-Za-z0-9_\-]+\.woff2)["']?\)\s*format\(["']woff2["']\)(?:\s*,\s*url\([^)]*\)\s*format\(["'][^"']*["']\))*"#
        guard let expression = try? NSRegularExpression(pattern: pattern) else { return css }
        let source = css as NSString
        var result = ""
        var last = 0
        for match in expression.matches(in: css, range: NSRange(location: 0, length: source.length)) {
            result += source.substring(with: NSRange(location: last, length: match.range.location - last))
            let name = source.substring(with: match.range(at: 1))
            if let data = font(name) {
                result += "src:url(data:font/woff2;base64,\(data.base64EncodedString())) format(\"woff2\")"
            } else {
                result += source.substring(with: match.range)
            }
            last = NSMaxRange(match.range)
        }
        result += source.substring(from: last)
        return result
    }
}

/// HTML for the system's rich-text conversion (Word, RTF, OpenDocument and Copy
/// as Rich Text). That conversion understands simple HTML and CSS only, so this
/// keeps to what it reads well.
public enum RichTextHTML {
    /// A small page around the document's HTML with plain, print-like styles.
    public static func page(for markdown: String) -> String {
        let body = simplify(ExportHTML.fragment(for: markdown))
        return """
        <!doctype html>
        <html>
        <head>
        <meta charset="utf-8">
        <style>
        \(css)
        </style>
        </head>
        <body>
        \(body)
        </body>
        </html>
        """
    }

    static let css = """
    body { font-family: "Helvetica Neue", Helvetica, Arial, sans-serif; font-size: 12pt; line-height: 1.4; color: #1f1f1f; }
    h1 { font-size: 22pt; } h2 { font-size: 18pt; } h3 { font-size: 15pt; }
    h4 { font-size: 13pt; } h5 { font-size: 12pt; } h6 { font-size: 11pt; color: #55555a; }
    code, pre, .math { font-family: Menlo, Courier, monospace; font-size: 10.5pt; }
    pre { background-color: #f2f2f2; }
    blockquote { color: #55555a; }
    table { border-collapse: collapse; }
    th, td { border: 1px solid #c8c8c8; padding: 3pt 6pt; }
    a { color: #0b63ce; }
    """

    /// Turns the parts the conversion can't show into ones it can: task-list
    /// checkboxes become ☐ and ☑, and math gets its `$` delimiters back so it
    /// reads as TeX.
    public static func simplify(_ html: String) -> String {
        var result = html
        result = replace(#"<input(?=[^>]*type="checkbox")(?=[^>]*\bchecked\b)[^>]*>\s?"#, in: result, with: "☑ ")
        result = replace(#"<input[^>]*type="checkbox"[^>]*>\s?"#, in: result, with: "☐ ")
        result = replace(#"<span class="math math-display">([^<]*)</span>"#, in: result, with: "<span class=\"math\">\\$\\$$1\\$\\$</span>")
        result = replace(#"<span class="math math-inline">([^<]*)</span>"#, in: result, with: "<span class=\"math\">\\$$1\\$</span>")
        return result
    }

    private static func replace(_ pattern: String, in text: String, with template: String) -> String {
        guard let expression = try? NSRegularExpression(pattern: pattern) else { return text }
        let range = NSRange(location: 0, length: (text as NSString).length)
        return expression.stringByReplacingMatches(in: text, range: range, withTemplate: template)
    }
}
