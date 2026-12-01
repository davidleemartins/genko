import Foundation

/// Renders a document's Markdown to the HTML fragment the preview shows.
public enum PreviewRenderer {
    /// HTML for the preview: cmark-gfm output with source positions, raw HTML
    /// left out, and `$…$` / `$$…$$` math as `<span class="math">` elements.
    public static func html(for markdown: String) -> String {
        let (protected, spans) = MathSpans.protect(markdown)
        let html = MarkdownHTMLRenderer.render(protected, options: [.sourcePositions])
        return MathSpans.restore(in: html, spans: spans)
    }
}
