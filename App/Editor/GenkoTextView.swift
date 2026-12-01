import AppKit
import GenkoCore

/// The editor's text view: a TextKit 2 `NSTextView` with a centered writing
/// column and Genko's Format commands.
final class GenkoTextView: NSTextView {
    var palette: EditorPalette = .standard

    /// Keeps the line being edited near the middle of the editor.
    var typewriterScrolling = false {
        didSet {
            guard typewriterScrolling != oldValue else { return }
            updateWritingColumn()
            if typewriterScrolling {
                centerInsertionPoint()
            } else {
                scrollRangeToVisible(selectedRange())
            }
        }
    }

    /// Vertical space above the first line and below the last.
    static let verticalInset: CGFloat = 40

    /// Builds a text view in a scroll view, set up for writing Markdown.
    static func makeScrollable() -> (NSScrollView, GenkoTextView) {
        let scrollView = NSScrollView()
        scrollView.hasVerticalScroller = true
        scrollView.hasHorizontalScroller = false
        scrollView.autohidesScrollers = true
        scrollView.borderType = .noBorder
        scrollView.drawsBackground = true
        scrollView.findBarPosition = .aboveContent

        let textView = GenkoTextView(usingTextLayoutManager: true)
        textView.autoresizingMask = [.width]
        textView.isVerticallyResizable = true
        textView.isHorizontallyResizable = false
        textView.minSize = .zero
        textView.maxSize = NSSize(width: CGFloat.greatestFiniteMagnitude, height: CGFloat.greatestFiniteMagnitude)
        if let container = textView.textContainer {
            container.widthTracksTextView = true
            container.containerSize = NSSize(width: 0, height: CGFloat.greatestFiniteMagnitude)
            container.lineFragmentPadding = 0
        }
        textView.configureForWriting()
        scrollView.documentView = textView
        return (scrollView, textView)
    }

    private func configureForWriting() {
        isRichText = false
        importsGraphics = false
        allowsUndo = true
        isEditable = true
        isSelectable = true
        drawsBackground = true
        usesFindBar = true
        isIncrementalSearchingEnabled = true
        usesFontPanel = false
        usesRuler = false
        smartInsertDeleteEnabled = false
        isAutomaticQuoteSubstitutionEnabled = false
        isAutomaticDashSubstitutionEnabled = false
        isAutomaticLinkDetectionEnabled = false
        isAutomaticDataDetectionEnabled = false
        isAutomaticTextReplacementEnabled = false
        if #available(macOS 15.0, *) {
            // macOS solves expressions ending in "=" as you type (Math Results), which rewrites
            // Markdown math such as `$$ 4*4= $$` into dollar amounts.
            mathExpressionCompletionType = .no
        }

        let defaults = UserDefaults.standard
        isContinuousSpellCheckingEnabled = defaults.bool(forKey: PreferenceKey.continuousSpellChecking)
        isGrammarCheckingEnabled = defaults.bool(forKey: PreferenceKey.grammarChecking)

        setAccessibilityLabel("Document text")
        textContainerInset = NSSize(width: CGFloat(WritingColumn.minimumMargin), height: Self.verticalInset)
    }

    // MARK: Writing column

    override func setFrameSize(_ newSize: NSSize) {
        super.setFrameSize(newSize)
        updateWritingColumn()
    }

    /// Centers a column about 72 characters wide. With typewriter scrolling, the
    /// space above and below the text is half the editor's height, so the first
    /// and last lines can reach the middle too.
    func updateWritingColumn() {
        let inset = CGFloat(WritingColumn.horizontalInset(
            viewWidth: Double(bounds.width),
            averageCharacterWidth: Double(palette.averageCharacterWidth)
        ))
        var vertical = Self.verticalInset
        if typewriterScrolling, let viewport = enclosingScrollView?.contentSize.height {
            vertical = max(Self.verticalInset, (viewport / 2).rounded())
        }
        if abs(textContainerInset.width - inset) > 0.5 || abs(textContainerInset.height - vertical) > 0.5 {
            textContainerInset = NSSize(width: inset, height: vertical)
            // TextKit 2 doesn't move the laid-out text or resize the view for a new
            // inset until its next layout pass, which otherwise waits for a click.
            textLayoutManager?.textViewportLayoutController.layoutViewport()
            needsDisplay = true
        }
    }

    // MARK: Typewriter scrolling

    /// Scrolls so the insertion point sits in the middle of the editor.
    func centerInsertionPoint() {
        guard typewriterScrolling, let scrollView = enclosingScrollView else { return }
        updateWritingColumn()
        // TextKit 2 sizes the view from estimates. Scrolling the insertion point into
        // view first lays out the text around it, so the view is tall enough to center it.
        scrollRangeToVisible(selectedRange())
        textLayoutManager?.textViewportLayoutController.layoutViewport()
        guard let midY = insertionPointMidY() else { return }
        let clip = scrollView.contentView
        let y = TypewriterScroll.originY(
            caretMidY: Double(midY),
            viewportHeight: Double(clip.bounds.height),
            contentHeight: Double(frame.height)
        )
        if abs(clip.bounds.origin.y - CGFloat(y)) > 0.5 {
            clip.scroll(to: NSPoint(x: clip.bounds.origin.x, y: CGFloat(y)))
            scrollView.reflectScrolledClipView(clip)
        }
    }

    /// The vertical middle of the insertion point, in the text view's coordinates.
    func insertionPointMidY() -> CGFloat? {
        guard let layoutManager = textLayoutManager,
              let content = layoutManager.textContentManager,
              let location = content.location(content.documentRange.location, offsetBy: selectedRange().location)
        else { return nil }
        let range = NSTextRange(location: location)
        layoutManager.ensureLayout(for: range)
        var caret: CGRect?
        layoutManager.enumerateTextSegments(in: range, type: .selection, options: [.rangeNotRequired]) { _, rect, _, _ in
            caret = rect
            return false
        }
        guard let caret else { return nil }
        return caret.midY + textContainerOrigin.y
    }

    // MARK: Move To

    /// Replaces the system Move To panel, which fails to open on some
    /// macOS versions (ViewBridge error 14), with a folder chooser.
    @objc(moveDocument:) func moveDocumentToFolder(_ sender: Any?) {
        guard let document = window?.windowController?.document as? NSDocument else { return }
        DocumentMover.chooseFolder(for: document, window: window, sender: sender)
    }

    override func validateUserInterfaceItem(_ item: NSValidatedUserInterfaceItem) -> Bool {
        if item.action == #selector(moveDocumentToFolder(_:)) {
            return window?.windowController?.document is NSDocument
        }
        return super.validateUserInterfaceItem(item)
    }

    // MARK: Spelling and grammar settings

    override func toggleContinuousSpellChecking(_ sender: Any?) {
        super.toggleContinuousSpellChecking(sender)
        UserDefaults.standard.set(isContinuousSpellCheckingEnabled, forKey: PreferenceKey.continuousSpellChecking)
    }

    override func toggleGrammarChecking(_ sender: Any?) {
        super.toggleGrammarChecking(sender)
        UserDefaults.standard.set(isGrammarCheckingEnabled, forKey: PreferenceKey.grammarChecking)
    }

    // MARK: Format commands

    @objc func formatBold(_ sender: Any?) { toggle(.bold, actionName: "Bold") }
    @objc func formatItalic(_ sender: Any?) { toggle(.italic, actionName: "Italic") }
    @objc func formatStrikethrough(_ sender: Any?) { toggle(.strikethrough, actionName: "Strikethrough") }
    @objc func formatInlineCode(_ sender: Any?) { toggle(.code, actionName: "Inline Code") }

    @objc func formatLink(_ sender: Any?) {
        apply(MarkdownFormatting.link(in: currentText, selection: selectedRange()), actionName: "Link")
    }

    @objc func formatCodeBlock(_ sender: Any?) {
        apply(MarkdownFormatting.codeBlock(in: currentText, selection: selectedRange()), actionName: "Code Block")
    }

    @objc func formatQuote(_ sender: Any?) { prefix(.quote, actionName: "Block Quote") }
    @objc func formatBulletedList(_ sender: Any?) { prefix(.bulletedList, actionName: "Bulleted List") }
    @objc func formatNumberedList(_ sender: Any?) { prefix(.numberedList, actionName: "Numbered List") }

    /// Inserts an empty table with a header row.
    func insertTable(rows: Int, columns: Int) {
        apply(MarkdownFormatting.table(rows: rows, columns: columns, in: currentText, selection: selectedRange()), actionName: "Insert Table")
    }

    @objc func formatHeading1(_ sender: Any?) { heading(1) }
    @objc func formatHeading2(_ sender: Any?) { heading(2) }
    @objc func formatHeading3(_ sender: Any?) { heading(3) }
    @objc func formatHeading4(_ sender: Any?) { heading(4) }
    @objc func formatHeading5(_ sender: Any?) { heading(5) }
    @objc func formatHeading6(_ sender: Any?) { heading(6) }

    private var currentText: NSString {
        (textStorage?.string ?? "") as NSString
    }

    private func toggle(_ style: MarkdownFormatting.Inline, actionName: String) {
        apply(MarkdownFormatting.toggleInline(style, in: currentText, selection: selectedRange()), actionName: actionName)
    }

    private func prefix(_ prefix: MarkdownFormatting.LinePrefix, actionName: String) {
        apply(MarkdownFormatting.toggleLinePrefix(prefix, in: currentText, selection: selectedRange()), actionName: actionName)
    }

    private func heading(_ level: Int) {
        prefix(.heading(level), actionName: "Heading \(level)")
    }

    /// Makes `edit` as one undoable change, the way typing would.
    func apply(_ edit: TextEdit, actionName: String) {
        guard isEditable, !hasMarkedText(), let storage = textStorage else { return }
        guard shouldChangeText(in: edit.range, replacementString: edit.replacement) else { return }
        storage.replaceCharacters(in: edit.range, with: edit.replacement)
        didChangeText()
        setSelectedRange(edit.selection)
        scrollRangeToVisible(edit.selection)
        undoManager?.setActionName(actionName)
    }
}
