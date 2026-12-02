import GenkoCore
import SwiftUI

/// Genko → Settings… (⌘,). Every setting applies right away to every window.
struct SettingsView: View {
    enum Tab: Hashable { case editor, appearance, writing, preview }
    @State private var tab = Tab.editor

    var body: some View {
        TabView(selection: $tab) {
            EditorSettings()
                .tabItem { Label("Editor", systemImage: "character.cursor.ibeam") }
                .tag(Tab.editor)
            AppearanceSettings()
                .tabItem { Label("Appearance", systemImage: "circle.lefthalf.filled") }
                .tag(Tab.appearance)
            WritingSettings()
                .tabItem { Label("Writing", systemImage: "text.alignleft") }
                .tag(Tab.writing)
            PreviewSettings()
                .tabItem { Label("Preview", systemImage: "rectangle.split.2x1") }
                .tag(Tab.preview)
        }
        .frame(width: 500)
    }
}

/// A short hint under a setting, lined up with its control.
private struct Hint: View {
    let text: String
    init(_ text: String) { self.text = text }

    var body: some View {
        Text(text)
            .font(.caption)
            .foregroundStyle(.secondary)
            .fixedSize(horizontal: false, vertical: true)
    }
}

struct EditorSettings: View {
    @AppStorage(PreferenceKey.editorFont) private var fontName = EditorFont.system.rawValue
    @AppStorage(PreferenceKey.fontSize) private var fontSize = EditorTextSettings.defaultSize
    @AppStorage(PreferenceKey.lineWidth) private var lineWidth = WritingColumn.targetCharacters

    private var font: EditorFont { EditorFont(rawValue: fontName) ?? .system }

    var body: some View {
        Form {
            Picker("Font:", selection: $fontName) {
                ForEach(EditorFont.allCases) { font in
                    Text(font.title).tag(font.rawValue)
                }
            }
            .accessibilityIdentifier("settingsFont")
            Hint("New York is the Mac's serif font, and SF Mono its monospaced one.")

            LabeledContent("Size:") {
                Stepper(value: $fontSize, in: EditorTextSettings.sizes, step: 1) {
                    Text("\(Int(fontSize)) pt").monospacedDigit()
                }
                .accessibilityIdentifier("settingsFontSize")
                .accessibilityValue("\(Int(fontSize)) points")
            }

            LabeledContent("Line width:") {
                VStack(alignment: .leading, spacing: 2) {
                    Slider(value: $lineWidth, in: WritingColumn.characterRange, step: 2) {
                        Text("Line width")
                    } minimumValueLabel: {
                        Text("Narrow")
                    } maximumValueLabel: {
                        Text("Wide")
                    }
                    .labelsHidden()
                    .accessibilityIdentifier("settingsLineWidth")
                    .accessibilityValue("\(Int(lineWidth)) characters")
                    Text("About \(Int(lineWidth)) characters a line")
                        .font(.caption)
                        .foregroundStyle(.secondary)
                        .monospacedDigit()
                }
            }

            sample
        }
        .padding(20)
    }

    /// A few lines in the chosen font and size, the way the editor shows them.
    private var sample: some View {
        let settings = EditorTextSettings(font: font, size: fontSize)
        let palette = AppTheme.light.palette(settings)
        return VStack(alignment: .leading, spacing: 6) {
            Text("# A Quiet Place to Write")
                .font(Font(palette.font(for: TextStyle(traits: [], headingLevel: 1)) as CTFont))
            (Text("Genko keeps the Markdown visible and only ")
                + Text("styles").bold()
                + Text(" it, so you can step back and read."))
                .font(Font(palette.bodyFont as CTFont))
        }
        .padding(14)
        .frame(maxWidth: .infinity, alignment: .leading)
        .background(RoundedRectangle(cornerRadius: 8).fill(Color(nsColor: .textBackgroundColor)))
        .overlay(RoundedRectangle(cornerRadius: 8).strokeBorder(Color(nsColor: .separatorColor)))
        .accessibilityElement(children: .combine)
        .accessibilityLabel("Sample text in the chosen font")
    }
}

struct AppearanceSettings: View {
    @AppStorage(PreferenceKey.theme) private var themeName = AppTheme.system.rawValue
    @AppStorage(PreferenceKey.showWordCount) private var showStatusBar = true

    var body: some View {
        Form {
            LabeledContent("Theme:") {
                HStack(spacing: 14) {
                    ForEach(AppTheme.allCases) { theme in
                        ThemeSwatch(theme: theme, selected: theme.rawValue == themeName) {
                            themeName = theme.rawValue
                        }
                    }
                }
            }
            Hint("The same themes as View → Theme.")
            Toggle("Show the status bar with the word count", isOn: $showStatusBar)
                .accessibilityIdentifier("settingsStatusBar")
        }
        .padding(20)
    }
}

/// A small picture of a theme's page, with its name, to pick it.
private struct ThemeSwatch: View {
    let theme: AppTheme
    let selected: Bool
    let choose: () -> Void

    var body: some View {
        Button(action: choose) {
            VStack(spacing: 5) {
                page
                    .frame(width: 64, height: 42)
                    .clipShape(RoundedRectangle(cornerRadius: 7))
                    .overlay(
                        RoundedRectangle(cornerRadius: 7)
                            .strokeBorder(selected ? Color.accentColor : Color(nsColor: .separatorColor),
                                          lineWidth: selected ? 2.5 : 1)
                    )
                Text(theme.title).font(.caption)
            }
        }
        .buttonStyle(.plain)
        .accessibilityLabel(theme.title)
        .accessibilityAddTraits(selected ? [.isSelected] : [])
        .accessibilityIdentifier("theme-\(theme.rawValue)")
    }

    @ViewBuilder private var page: some View {
        switch theme {
        case .system:
            HStack(spacing: 0) {
                lines(paper: .white, ink: Color(white: 0.55))
                lines(paper: Color(white: 0.12), ink: Color(white: 0.6))
            }
        case .light: lines(paper: .white, ink: Color(white: 0.35))
        case .dark: lines(paper: Color(white: 0.12), ink: Color(white: 0.75))
        case .sepia:
            lines(paper: Color(nsColor: EditorPalette.sepia.background), ink: Color(nsColor: EditorPalette.sepia.text))
        }
    }

    private func lines(paper: Color, ink: Color) -> some View {
        VStack(alignment: .leading, spacing: 4) {
            ForEach([1.0, 0.7, 0.85], id: \.self) { width in
                GeometryReader { proxy in
                    Capsule().fill(ink.opacity(0.7)).frame(width: proxy.size.width * width, height: 3)
                }
                .frame(height: 3)
            }
        }
        .padding(8)
        .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .topLeading)
        .background(paper)
    }
}

struct WritingSettings: View {
    @AppStorage(PreferenceKey.continuousSpellChecking) private var spelling = true
    @AppStorage(PreferenceKey.grammarChecking) private var grammar = true
    @AppStorage(PreferenceKey.focusUnit) private var focusUnitName = FocusUnit.sentence.rawValue
    @AppStorage(PreferenceKey.focusDim) private var focusDimName = FocusDim.medium.rawValue
    @AppStorage(PreferenceKey.typewriterScrolling) private var typewriter = false

    var body: some View {
        Form {
            LabeledContent("Spelling:") {
                VStack(alignment: .leading, spacing: 6) {
                    Toggle("Check spelling while typing", isOn: $spelling)
                        .accessibilityIdentifier("settingsSpelling")
                    Toggle("Check grammar with spelling", isOn: $grammar)
                        .accessibilityIdentifier("settingsGrammar")
                }
            }
            Picker("Focus mode:", selection: $focusUnitName) {
                Text("Sentence").tag(FocusUnit.sentence.rawValue)
                Text("Paragraph").tag(FocusUnit.paragraph.rawValue)
            }
            .pickerStyle(.segmented)
            .fixedSize()
            .accessibilityIdentifier("settingsFocusUnit")
            Picker("Dim the rest:", selection: $focusDimName) {
                ForEach(FocusDim.allCases) { dim in
                    Text(dim.title).tag(dim.rawValue)
                }
            }
            .pickerStyle(.segmented)
            .fixedSize()
            .accessibilityIdentifier("settingsFocusDim")
            Hint("Focus mode also hides the preview while it's on.")
            LabeledContent("Typewriter:") {
                Toggle("Keep the line I'm typing in the middle of the window", isOn: $typewriter)
                    .accessibilityIdentifier("settingsTypewriter")
            }
        }
        .padding(20)
    }
}

struct PreviewSettings: View {
    @AppStorage(PreferenceKey.showPreview) private var showPreview = false
    @AppStorage(PreferenceKey.previewLayout) private var layoutName = PreviewLayout.sideBySide.rawValue

    var body: some View {
        Form {
            LabeledContent("Show preview:") {
                Toggle("Open new documents with the preview showing", isOn: $showPreview)
                    .accessibilityIdentifier("settingsShowPreview")
            }
            Picker("Layout:", selection: $layoutName) {
                ForEach(PreviewLayout.allCases) { layout in
                    Text(layout.title).tag(layout.rawValue)
                }
            }
            .fixedSize()
            .accessibilityIdentifier("settingsPreviewLayout")
        }
        .padding(20)
    }
}
