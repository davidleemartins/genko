import Foundation
import cmark_gfm
import cmark_gfm_extensions

/// Options for ``MarkdownHTMLRenderer``.
public struct MarkdownHTMLOptions: OptionSet, Sendable {
    public let rawValue: Int

    public init(rawValue: Int) {
        self.rawValue = rawValue
    }

    /// Adds `data-sourcepos="line:col-line:col"` attributes to block elements.
    /// The preview uses these to keep its scroll position in step with the editor.
    public static let sourcePositions = MarkdownHTMLOptions(rawValue: 1 << 0)

    /// Passes raw HTML in the document through to the output.
    /// When this is off, raw HTML is replaced with a comment.
    public static let rawHTML = MarkdownHTMLOptions(rawValue: 1 << 1)

    /// Turns straight quotes, `--` and `...` into typographic punctuation.
    public static let smartPunctuation = MarkdownHTMLOptions(rawValue: 1 << 2)

    public static let `default`: MarkdownHTMLOptions = [.sourcePositions]
}

/// Renders GitHub-flavored Markdown to an HTML fragment with cmark-gfm.
///
/// Supported syntax: CommonMark plus tables, task lists, strikethrough,
/// autolinks and footnotes.
public enum MarkdownHTMLRenderer {
    /// The cmark-gfm syntax extensions Genko turns on.
    public static let extensionNames = ["table", "strikethrough", "autolink", "tasklist"]

    private static let registerExtensions: Void = {
        cmark_gfm_core_extensions_ensure_registered()
    }()

    /// Returns the HTML fragment (no `<html>` or `<body>`) for `markdown`.
    public static func render(_ markdown: String, options: MarkdownHTMLOptions = .default) -> String {
        _ = registerExtensions

        var cmarkOptions: Int32 = CMARK_OPT_FOOTNOTES | CMARK_OPT_VALIDATE_UTF8
        if options.contains(.sourcePositions) {
            cmarkOptions |= CMARK_OPT_SOURCEPOS
        }
        if options.contains(.rawHTML) {
            cmarkOptions |= CMARK_OPT_UNSAFE
        }
        if options.contains(.smartPunctuation) {
            cmarkOptions |= CMARK_OPT_SMART
        }

        guard let parser = cmark_parser_new(cmarkOptions) else { return "" }
        defer { cmark_parser_free(parser) }

        for name in extensionNames {
            if let syntaxExtension = cmark_find_syntax_extension(name) {
                cmark_parser_attach_syntax_extension(parser, syntaxExtension)
            }
        }

        var source = markdown
        source.withUTF8 { bytes in
            guard let base = bytes.baseAddress, !bytes.isEmpty else { return }
            base.withMemoryRebound(to: CChar.self, capacity: bytes.count) { pointer in
                cmark_parser_feed(parser, pointer, bytes.count)
            }
        }

        guard let document = cmark_parser_finish(parser) else { return "" }
        defer { cmark_node_free(document) }

        guard let html = cmark_render_html(document, cmarkOptions, cmark_parser_get_syntax_extensions(parser)) else {
            return ""
        }
        defer { free(html) }
        return String(cString: html)
    }
}
