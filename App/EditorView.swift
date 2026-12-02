import GenkoCore
import SwiftUI

/// A document window: the editor, the preview when it's shown, and the word count.
struct EditorView: View {
    let document: MarkdownDocument
    let fileURL: URL?

    @StateObject private var controller = EditorController()
    @StateObject private var preview = PreviewController()
    @StateObject private var exporter = DocumentExporter()
    @Environment(\.undoManager) private var undoManager

    @AppStorage(PreferenceKey.theme) private var themeName = AppTheme.system.rawValue
    @AppStorage(PreferenceKey.showWordCount) private var showWordCount = true
    @AppStorage(PreferenceKey.previewLayout) private var layoutName = PreviewLayout.sideBySide.rawValue
    @AppStorage(PreferenceKey.focusMode) private var focusMode = false
    @AppStorage(PreferenceKey.focusUnit) private var focusUnitName = FocusUnit.sentence.rawValue
    @AppStorage(PreferenceKey.typewriterScrolling) private var typewriterScrolling = false
    @AppStorage(PreferenceKey.editorFont) private var fontName = EditorFont.system.rawValue
    @AppStorage(PreferenceKey.fontSize) private var fontSize = EditorTextSettings.defaultSize
    @AppStorage(PreferenceKey.lineWidth) private var lineWidth = WritingColumn.targetCharacters
    @AppStorage(PreferenceKey.focusDim) private var focusDimName = FocusDim.medium.rawValue
    @AppStorage(PreferenceKey.draftMode) private var draftMode = false
    @State private var showTableSheet = false
    /// Each window shows or hides its own preview. New windows start the way the last one was left.
    @State private var showPreview = UserDefaults.standard.bool(forKey: PreferenceKey.showPreview)

    private var theme: AppTheme {
        AppTheme(rawValue: themeName) ?? .system
    }

    /// The font, size and dimming from Settings.
    private var textSettings: EditorTextSettings {
        EditorTextSettings(
            font: EditorFont(rawValue: fontName) ?? .system,
            size: fontSize,
            focusDim: FocusDim(rawValue: focusDimName) ?? .medium
        )
    }

    /// The theme's colors with the text settings.
    private var palette: EditorPalette {
        theme.palette(textSettings)
    }

    private var layout: PreviewLayout {
        PreviewLayout(rawValue: layoutName) ?? .sideBySide
    }

    /// Focus mode hides the preview while it's on and brings it back afterwards.
    private var previewShown: Bool {
        showPreview && !focusMode
    }

    /// The View menu's Show Preview. Turning the preview on ends focus mode.
    private var previewToggle: Binding<Bool> {
        Binding(
            get: { previewShown },
            set: { visible in
                showPreview = visible
                if visible { focusMode = false }
            }
        )
    }

    var body: some View {
        VStack(spacing: 0) {
            content
            if showWordCount && !focusMode {
                StatusBar(counts: controller.counts, draftMode: draftMode)
            }
        }
        .background(Color(nsColor: palette.background))
        .frame(minWidth: 480, minHeight: 360)
        .toolbar(id: "format") { FormatToolbar(showTableSheet: $showTableSheet) }
        // .automatic, not .visible, so View → Hide Toolbar still works outside focus mode.
        .toolbar(focusMode ? .hidden : .automatic, for: .windowToolbar)
        .sheet(isPresented: $showTableSheet) {
            TableSheet(isPresented: $showTableSheet) { rows, columns in
                controller.textView?.insertTable(rows: rows, columns: columns)
            }
        }
        .focusedSceneValue(\.previewVisible, previewToggle)
        .focusedSceneValue(\.tableSheetVisible, $showTableSheet)
        .focusedSceneValue(\.documentExporter, exporter)
        .onChange(of: focusMode) {
            applyFocusMode()
            updatePreview()
        }
        .onChange(of: focusUnitName) { applyFocusMode() }
        .onChange(of: typewriterScrolling) {
            controller.textView?.typewriterScrolling = typewriterScrolling
        }
        .onChange(of: textSettings) { controller.setPalette(palette) }
        .onChange(of: lineWidth) { controller.textView?.columnCharacters = lineWidth }
        .onChange(of: draftMode) { controller.textView?.draftMode = draftMode }
        .onAppear(perform: setUp)
        .onDisappear { preview.closeWindow() }
        .onChange(of: themeName) {
            AppearanceSync.apply(theme)
            controller.setPalette(palette)
            preview.setTheme(theme)
        }
        .onChange(of: ObjectIdentifier(document)) {
            // Revert hands the window a fresh document.
            controller.undoManager = undoManager
            controller.load(document)
        }
        .onChange(of: fileURL) {
            exporter.fileURL = fileURL
            preview.setFolder(fileURL?.deletingLastPathComponent())
            updatePreview()
        }
        .onChange(of: showPreview) {
            UserDefaults.standard.set(showPreview, forKey: PreferenceKey.showPreview)
            updatePreview()
        }
        .onChange(of: layoutName) { updatePreview() }
    }

    @ViewBuilder private var content: some View {
        let editor = controller.makeEditorViewIfNeeded()
        if previewShown && layout == .sideBySide {
            SplitHost(left: editor, right: preview.webView)
        } else if previewShown && layout == .previewOnly {
            HostedView(view: preview.webView)
        } else {
            HostedView(view: editor)
        }
    }

    private func setUp() {
        AppearanceSync.apply(theme)
        controller.undoManager = undoManager
        controller.setPalette(palette)
        controller.textView?.columnCharacters = lineWidth
        controller.textView?.draftMode = draftMode
        controller.onTextChange = { [weak preview] text in preview?.textDidChange(text) }
        controller.onScroll = { [weak preview] offset, fraction in
            preview?.editorDidScroll(offset: offset, fraction: fraction)
        }
        preview.onWindowClose = { showPreview = false }
        exporter.text = { [weak controller] in controller?.textView?.string ?? controller?.document?.text ?? "" }
        exporter.selectedText = { [weak controller] in
            guard let textView = controller?.textView else { return nil }
            let range = textView.selectedRange()
            guard range.length > 0 else { return nil }
            return (textView.string as NSString).substring(with: range)
        }
        // In Preview Only, the editor is out of the window and the preview is in it.
        exporter.window = { [weak controller, weak preview] in controller?.textView?.window ?? preview?.webView.window }
        exporter.fileURL = fileURL
        preview.setTheme(theme)
        preview.setFolder(fileURL?.deletingLastPathComponent())
        controller.load(document)
        updatePreview()
        DispatchQueue.main.async {
            if let textView = controller.textView {
                textView.window?.makeFirstResponder(textView)
                textView.typewriterScrolling = typewriterScrolling
            }
            applyFocusMode()
        }
    }

    /// Dims all but the current sentence or paragraph, and hides the window's title,
    /// toolbar, status bar and preview while focus mode is on.
    private func applyFocusMode() {
        let unit = FocusUnit(rawValue: focusUnitName) ?? .sentence
        controller.setFocus(focusMode ? unit : nil)
        if let window = controller.textView?.window {
            window.titleVisibility = focusMode ? .hidden : .visible
            window.titlebarAppearsTransparent = focusMode
        }
    }

    /// Shows or hides the preview to match the window's setting and the chosen layout.
    private func updatePreview() {
        preview.isActive = previewShown
        if previewShown && layout == .separateWindow {
            // Wait a turn so the editor is in its window.
            DispatchQueue.main.async {
                preview.showWindow(title: previewTitle, beside: controller.textView?.window)
            }
        } else {
            preview.closeWindow()
        }
        if !(previewShown && layout == .previewOnly) {
            DispatchQueue.main.async {
                if let textView = controller.textView, let window = textView.window,
                   !(window.firstResponder is NSTextView) {
                    window.makeFirstResponder(textView)
                }
                controller.reportScroll()
            }
        }
    }

    private var previewTitle: String {
        let name = fileURL?.deletingPathExtension().lastPathComponent ?? "Untitled"
        return "\(name) Preview"
    }
}

/// Lets the View menu show and hide the preview of the focused window.
struct PreviewVisibleKey: FocusedValueKey {
    typealias Value = Binding<Bool>
}

/// Lets the Format menu open the focused window's Insert Table sheet.
struct TableSheetVisibleKey: FocusedValueKey {
    typealias Value = Binding<Bool>
}

extension FocusedValues {
    var previewVisible: Binding<Bool>? {
        get { self[PreviewVisibleKey.self] }
        set { self[PreviewVisibleKey.self] = newValue }
    }

    var tableSheetVisible: Binding<Bool>? {
        get { self[TableSheetVisibleKey.self] }
        set { self[TableSheetVisibleKey.self] = newValue }
    }
}

/// Sets the app's light or dark appearance from the chosen theme.
enum AppearanceSync {
    static func apply(_ theme: AppTheme) {
        switch theme.colorScheme {
        case .light: NSApp.appearance = NSAppearance(named: .aqua)
        case .dark: NSApp.appearance = NSAppearance(named: .darkAqua)
        default: NSApp.appearance = nil
        }
    }
}
