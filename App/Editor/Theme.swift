import AppKit
import SwiftUI
import GenkoCore

/// The editor's color theme.
enum AppTheme: String, CaseIterable, Identifiable {
    case system
    case light
    case dark
    case sepia

    var id: String { rawValue }

    var title: String {
        switch self {
        case .system: return "Match System"
        case .light: return "Light"
        case .dark: return "Dark"
        case .sepia: return "Sepia"
        }
    }

    /// The appearance the window uses. `nil` follows the system setting.
    var colorScheme: ColorScheme? {
        switch self {
        case .system: return nil
        case .light, .sepia: return .light
        case .dark: return .dark
        }
    }

    var palette: EditorPalette {
        switch self {
        case .system, .light, .dark: return .standard
        case .sepia: return .sepia
        }
    }
}

/// Colors and fonts for the editor, and the text attributes for each Markdown style.
final class EditorPalette {
    let background: NSColor
    let text: NSColor
    let dimmed: NSColor
    let link: NSColor
    let quote: NSColor
    let codeBackground: NSColor
    let insertionPoint: NSColor

    let fontSize: CGFloat
    let lineHeightMultiple: CGFloat

    private var cache: [TextStyle: [NSAttributedString.Key: Any]] = [:]

    init(background: NSColor, text: NSColor, dimmed: NSColor, link: NSColor, quote: NSColor,
         codeBackground: NSColor, insertionPoint: NSColor, fontSize: CGFloat = 16, lineHeightMultiple: CGFloat = 1.3) {
        self.background = background
        self.text = text
        self.dimmed = dimmed
        self.link = link
        self.quote = quote
        self.codeBackground = codeBackground
        self.insertionPoint = insertionPoint
        self.fontSize = fontSize
        self.lineHeightMultiple = lineHeightMultiple
    }

    /// Follows the system's light or dark appearance.
    static let standard = EditorPalette(
        background: .textBackgroundColor,
        text: .textColor,
        dimmed: .tertiaryLabelColor,
        link: .linkColor,
        quote: .secondaryLabelColor,
        codeBackground: NSColor(name: "GenkoCodeBackground") { appearance in
            appearance.bestMatch(from: [.darkAqua, .aqua]) == .darkAqua
                ? NSColor(white: 1, alpha: 0.08)
                : NSColor(white: 0, alpha: 0.05)
        },
        insertionPoint: .textColor
    )

    /// Warm paper colors.
    static let sepia = EditorPalette(
        background: NSColor(srgbRed: 0.961, green: 0.933, blue: 0.863, alpha: 1),
        text: NSColor(srgbRed: 0.290, green: 0.231, blue: 0.165, alpha: 1),
        dimmed: NSColor(srgbRed: 0.290, green: 0.231, blue: 0.165, alpha: 0.42),
        link: NSColor(srgbRed: 0.588, green: 0.294, blue: 0.110, alpha: 1),
        quote: NSColor(srgbRed: 0.420, green: 0.353, blue: 0.271, alpha: 1),
        codeBackground: NSColor(srgbRed: 0.290, green: 0.231, blue: 0.165, alpha: 0.07),
        insertionPoint: NSColor(srgbRed: 0.588, green: 0.294, blue: 0.110, alpha: 1)
    )

    /// Text outside the focused sentence or paragraph in focus mode.
    var focusDimmed: NSColor { text.withAlphaComponent(0.3) }

    // MARK: Fonts

    var bodyFont: NSFont { font(for: .plain) }

    /// How much larger each heading level is than body text.
    static let headingScales: [CGFloat] = [1.0, 1.6, 1.4, 1.25, 1.12, 1.05, 1.0]

    func font(for style: TextStyle) -> NSFont {
        let traits = style.traits
        let level = min(max(style.headingLevel, 0), 6)
        let size = (fontSize * Self.headingScales[level]).rounded()
        let isCode = traits.contains(.inlineCode) || traits.contains(.codeBlock)
        let bold = traits.contains(.strong) || level > 0
        let weight: NSFont.Weight = bold ? (level > 0 && level <= 3 ? .bold : .semibold) : .regular

        var font = isCode
            ? NSFont.monospacedSystemFont(ofSize: (size * 0.9).rounded(), weight: weight)
            : NSFont.systemFont(ofSize: size, weight: weight)
        if traits.contains(.emphasis) {
            let descriptor = font.fontDescriptor.withSymbolicTraits(font.fontDescriptor.symbolicTraits.union(.italic))
            font = NSFont(descriptor: descriptor, size: font.pointSize) ?? font
        }
        return font
    }

    /// The average width of a body-text character, for sizing the writing column.
    lazy var averageCharacterWidth: CGFloat = {
        let sample = "the quick brown fox jumps over a lazy dog " as NSString
        let width = sample.size(withAttributes: [.font: bodyFont]).width
        return width / CGFloat(sample.length)
    }()

    // MARK: Attributes

    func attributes(for style: TextStyle) -> [NSAttributedString.Key: Any] {
        if let cached = cache[style] {
            return cached
        }
        let traits = style.traits
        var attributes: [NSAttributedString.Key: Any] = [
            .font: font(for: style),
            .paragraphStyle: paragraphStyle(headingLevel: style.headingLevel),
            .genkoStyle: style.packed,
        ]

        let color: NSColor
        if traits.contains(.syntaxMark) || traits.contains(.listMarker) {
            color = dimmed
        } else if traits.contains(.link) {
            color = link
        } else if traits.contains(.blockQuote) {
            color = quote
        } else {
            color = text
        }
        attributes[.foregroundColor] = color

        if traits.contains(.strikethrough) && !traits.contains(.syntaxMark) {
            attributes[.strikethroughStyle] = NSUnderlineStyle.single.rawValue
            attributes[.strikethroughColor] = dimmed
        }
        if traits.contains(.inlineCode) && !traits.contains(.codeBlock) {
            attributes[.backgroundColor] = codeBackground
        }

        cache[style] = attributes
        return attributes
    }

    private func paragraphStyle(headingLevel: Int) -> NSParagraphStyle {
        let style = NSMutableParagraphStyle()
        style.lineHeightMultiple = lineHeightMultiple
        if headingLevel > 0 {
            style.lineHeightMultiple = 1.1
            style.paragraphSpacingBefore = fontSize * (headingLevel <= 2 ? 0.6 : 0.3)
        }
        return style
    }

    /// Attributes for text typed before the styler catches up.
    var typingAttributes: [NSAttributedString.Key: Any] {
        attributes(for: .plain)
    }
}

extension NSAttributedString.Key {
    /// The Markdown style a run was given, packed with `TextStyle.packed`.
    /// Text typed next reads it to pick its own style.
    static let genkoStyle = NSAttributedString.Key("com.davidleemartins.genko.style")
}
