import AppKit
import Combine
import GenkoCore

/// Keeps one editor's text styled, its document current and its word count fresh.
///
/// Edits are collected as they happen. After a short pause in typing, only the
/// blocks they touched are re-styled. Loading a document or changing the theme
/// styles the whole text, in the background when the text is long.
final class EditorController: NSObject, ObservableObject, NSTextStorageDelegate, NSTextViewDelegate {
    /// How long typing has to pause before the edited blocks are re-styled.
    static let restyleDelay: TimeInterval = 0.2
    /// How long typing has to pause before the word count updates.
    static let wordCountDelay: TimeInterval = 0.4
    /// Ranges longer than this (in UTF-16 units) are styled in the background.
    static let synchronousLimit = 20_000

    @Published private(set) var counts = TextCounts.zero
    var wordCount: Int { counts.words }

    /// What focus mode keeps undimmed, or nil when focus mode is off.
    private(set) var focusUnit: FocusUnit?
    /// The undimmed range in focus mode, as last applied.
    private(set) var focusedRange: NSRange?

    private(set) weak var textView: GenkoTextView?
    /// The editor's scroll view, made once and kept, so switching preview
    /// layouts never rebuilds the text view or loses its undo history.
    private(set) var editorView: NSScrollView?
    private(set) var document: MarkdownDocument?
    weak var undoManager: UndoManager?

    private(set) var palette: EditorPalette = .standard

    /// The part of the text edited since the last restyle, in current offsets.
    private var dirtyRange: NSRange?
    /// Fenced code regions as of the last restyle, shifted to current offsets.
    private var fences: [NSRange] = []
    /// Bumped on every edit, so background work can tell it went stale.
    private var generation = 0
    private var isApplyingStyles = false

    private var restyleWork: DispatchWorkItem?
    private var wordCountWork: DispatchWorkItem?
    private let workQueue = DispatchQueue(label: "com.davidleemartins.genko.styling", qos: .userInitiated)

    /// Called with the full text after each change, and after loading.
    var onTextChange: ((String) -> Void)?
    /// Called when the editor scrolls, with the UTF-16 offset of the first visible
    /// line and how far (0 to 1) that line is scrolled past the top.
    var onScroll: ((Int, Double) -> Void)?

    private var scrollObserver: NSObjectProtocol?

    deinit {
        if let scrollObserver {
            NotificationCenter.default.removeObserver(scrollObserver)
        }
    }

    // MARK: Setup

    /// The editor's scroll view, made on first use.
    func makeEditorViewIfNeeded() -> NSScrollView {
        if let editorView { return editorView }
        let (scrollView, textView) = GenkoTextView.makeScrollable()
        attach(textView)
        return scrollView
    }

    func attach(_ textView: GenkoTextView) {
        self.textView = textView
        editorView = textView.enclosingScrollView
        textView.delegate = self
        textView.textStorage?.delegate = self
        applyPaletteToView()

        if let scrollObserver {
            NotificationCenter.default.removeObserver(scrollObserver)
            self.scrollObserver = nil
        }
        if let clipView = textView.enclosingScrollView?.contentView {
            clipView.postsBoundsChangedNotifications = true
            scrollObserver = NotificationCenter.default.addObserver(
                forName: NSView.boundsDidChangeNotification, object: clipView, queue: .main
            ) { [weak self] _ in
                self?.reportScroll()
            }
        }
    }

    /// Works out which line is at the top of the editor and reports it.
    func reportScroll() {
        guard let onScroll, let position = topVisiblePosition() else { return }
        onScroll(position.offset, position.fraction)
    }

    /// The first visible paragraph's UTF-16 offset, and how far it's scrolled past the top.
    func topVisiblePosition() -> (offset: Int, fraction: Double)? {
        guard let textView,
              let layoutManager = textView.textLayoutManager,
              let contentManager = layoutManager.textContentManager else { return nil }
        let top = textView.visibleRect.minY - textView.textContainerOrigin.y
        if top <= 0 { return (0, 0) }
        guard let fragment = layoutManager.textLayoutFragment(for: CGPoint(x: 0, y: top)) else { return nil }
        let offset = contentManager.offset(from: contentManager.documentRange.location, to: fragment.rangeInElement.location)
        let frame = fragment.layoutFragmentFrame
        let fraction = frame.height > 0 ? min(max((top - frame.minY) / frame.height, 0), 1) : 0
        return (offset, Double(fraction))
    }

    /// Shows `document` in the editor, replacing whatever was there.
    func load(_ document: MarkdownDocument) {
        self.document = document
        guard let textView, let storage = textView.textStorage else { return }
        cancelPendingWork()
        isApplyingStyles = true
        storage.setAttributedString(NSAttributedString(string: document.text, attributes: palette.typingAttributes))
        isApplyingStyles = false
        textView.setSelectedRange(NSRange(location: 0, length: 0))
        textView.typingAttributes = palette.typingAttributes
        restyleAll()
        updateWordCount(after: 0)
        onTextChange?(document.text)
        updateFocus()
    }

    func setPalette(_ palette: EditorPalette) {
        guard palette !== self.palette else { return }
        self.palette = palette
        applyPaletteToView()
        restyleAll()
        updateFocus()
    }

    private func applyPaletteToView() {
        guard let textView else { return }
        textView.palette = palette
        textView.backgroundColor = palette.background
        textView.insertionPointColor = palette.insertionPoint
        textView.font = palette.bodyFont
        textView.typingAttributes = palette.typingAttributes
        textView.enclosingScrollView?.backgroundColor = palette.background
        textView.updateWritingColumn()
    }

    // MARK: Edits

    func textStorage(
        _ textStorage: NSTextStorage,
        didProcessEditing editedMask: NSTextStorageEditActions,
        range editedRange: NSRange,
        changeInLength delta: Int
    ) {
        guard editedMask.contains(.editedCharacters), !isApplyingStyles else { return }
        generation += 1
        fences = FencedCodeRegions.shifted(fences, after: editedRange.location, by: delta)
        dirtyRange = RestyleRange.merge(dirtyRange, withEdit: editedRange, changeInLength: delta, textLength: textStorage.length)
        scheduleRestyle()
    }

    func textDidChange(_ notification: Notification) {
        guard let textView else { return }
        let text = textView.string
        document?.text = text
        updateWordCount(after: Self.wordCountDelay)
        onTextChange?(text)
        updateFocus()
        if textView.typewriterScrolling {
            DispatchQueue.main.async { [weak textView] in textView?.centerInsertionPoint() }
        }
    }

    func textViewDidChangeSelection(_ notification: Notification) {
        guard let textView, !isApplyingStyles else { return }
        updateFocus()
        if textView.typewriterScrolling {
            textView.centerInsertionPoint()
        }
    }

    func undoManager(for view: NSTextView) -> UndoManager? {
        undoManager
    }

    /// Picks the style for new text from the block it's typed in, rather than
    /// copying the character before. Otherwise text typed after `**bold**` would
    /// look bold until the next restyle.
    func textView(
        _ textView: NSTextView,
        shouldChangeTypingAttributes oldTypingAttributes: [String: Any],
        toAttributes newTypingAttributes: [NSAttributedString.Key: Any]
    ) -> [NSAttributedString.Key: Any] {
        palette.attributes(for: typingStyle(in: textView))
    }

    func typingStyle(in textView: NSTextView) -> TextStyle {
        guard let storage = textView.textStorage else { return .plain }
        let location = min(textView.selectedRange().location, storage.length)
        guard location > 0 else { return .plain }
        let character = (storage.string as NSString).character(at: location - 1)
        let packed = storage.attribute(.genkoStyle, at: location - 1, effectiveRange: nil) as? Int
        return TypingStyle.style(
            after: packed.map(TextStyle.init(packed:)) ?? .plain,
            afterLineBreak: character == 0x0A || character == 0x0D
        )
    }

    // MARK: Restyling

    private func scheduleRestyle() {
        restyleWork?.cancel()
        let work = DispatchWorkItem { [weak self] in self?.flushRestyle() }
        restyleWork = work
        DispatchQueue.main.asyncAfter(deadline: .now() + Self.restyleDelay, execute: work)
    }

    /// Re-styles the blocks edited since the last restyle. Tests call this directly.
    func flushRestyle() {
        restyleWork?.cancel()
        restyleWork = nil
        guard let dirty = dirtyRange, let textView, let storage = textView.textStorage else { return }
        if textView.hasMarkedText() {
            // Leave text that's still being composed alone.
            scheduleRestyle()
            return
        }
        dirtyRange = nil
        let text = storage.string as NSString
        let newFences = FencedCodeRegions.regions(in: text)
        let range = RestyleRange.range(forEdit: dirty, in: text, oldFences: fences, newFences: newFences)
        fences = newFences

        if range.length <= Self.synchronousLimit {
            apply(MarkdownStyler.runs(for: text, in: range))
        } else {
            restyleInBackground(range)
        }
    }

    /// Styles the whole text: right away when it's short, in the background otherwise.
    func restyleAll() {
        guard let storage = textView?.textStorage else { return }
        let text = storage.string as NSString
        fences = FencedCodeRegions.regions(in: text)
        dirtyRange = nil
        let range = NSRange(location: 0, length: text.length)
        if range.length <= Self.synchronousLimit {
            apply(MarkdownStyler.runs(for: text, in: range))
        } else {
            restyleInBackground(range)
        }
    }

    /// Styles the whole text before returning. Tests use this on long documents.
    func restyleAllNow() {
        guard let storage = textView?.textStorage else { return }
        let text = storage.string as NSString
        fences = FencedCodeRegions.regions(in: text)
        dirtyRange = nil
        apply(MarkdownStyler.runs(for: text, in: NSRange(location: 0, length: text.length)))
    }

    private func restyleInBackground(_ range: NSRange) {
        guard let storage = textView?.textStorage else { return }
        let snapshot = NSString(string: storage.string)
        let started = generation
        workQueue.async { [weak self] in
            let runs = MarkdownStyler.runs(for: snapshot, in: range)
            DispatchQueue.main.async {
                guard let self else { return }
                if self.generation == started {
                    self.apply(runs)
                } else if let storage = self.textView?.textStorage {
                    // The text changed meanwhile. Mark the range dirty again and retry.
                    let length = storage.length
                    let start = min(range.location, length)
                    let stale = NSRange(location: start, length: min(NSMaxRange(range), length) - start)
                    self.dirtyRange = self.dirtyRange.map { NSUnionRange($0, stale) } ?? stale
                    self.scheduleRestyle()
                }
            }
        }
    }

    private func apply(_ runs: [StyledRun]) {
        guard let storage = textView?.textStorage, !runs.isEmpty else { return }
        isApplyingStyles = true
        storage.beginEditing()
        let length = storage.length
        var styled: NSRange?
        for run in runs where NSMaxRange(run.range) <= length {
            storage.setAttributes(palette.attributes(for: run.style), range: run.range)
            styled = styled.map { NSUnionRange($0, run.range) } ?? run.range
        }
        storage.endEditing()
        isApplyingStyles = false
        // Restyling resets colors, so dim the restyled text again in focus mode.
        if focusedRange != nil, let styled {
            applyFocusColors(in: styled)
        }
    }

    private func cancelPendingWork() {
        restyleWork?.cancel()
        restyleWork = nil
        wordCountWork?.cancel()
        wordCountWork = nil
        dirtyRange = nil
        generation += 1
    }

    // MARK: Focus mode

    /// Turns focus mode on for `unit`, or off with nil.
    func setFocus(_ unit: FocusUnit?) {
        focusUnit = unit
        updateFocus()
    }

    /// Dims everything but the sentence or paragraph around the insertion point.
    /// The dimmed color is set on the text itself, like the Markdown styling: TextKit 2
    /// doesn't reliably redraw rendering attributes, and David saw text stay grey
    /// after focus mode was turned off. Colors aren't saved in the document.
    func updateFocus() {
        guard let textView, let storage = textView.textStorage else { return }
        let previous = focusedRange
        let text = storage.string as NSString
        let focus = focusUnit.map { FocusRange.range($0, in: text, at: textView.selectedRange().location) }
        focusedRange = focus
        guard focus != previous else { return }
        if let previous, let focus {
            applyFocusColors(in: FocusRange.span(covering: previous, focus, length: text.length))
        } else {
            applyFocusColors(in: NSRange(location: 0, length: text.length))
        }
    }

    /// Sets each character's color in `range`: its style's own color inside the
    /// focused range, or the dimmed color outside it while focus mode is on.
    private func applyFocusColors(in range: NSRange) {
        guard let storage = textView?.textStorage else { return }
        let length = storage.length
        let range = NSIntersectionRange(range, NSRange(location: 0, length: length))
        guard range.length > 0 else { return }

        var runs: [(NSRange, NSColor)] = []
        storage.enumerateAttribute(.genkoStyle, in: range) { value, run, _ in
            let style = (value as? Int).map(TextStyle.init(packed:)) ?? .plain
            let color = palette.attributes(for: style)[.foregroundColor] as? NSColor ?? palette.text
            runs.append((run, color))
        }

        isApplyingStyles = true
        storage.beginEditing()
        for (run, color) in runs {
            storage.addAttribute(.foregroundColor, value: color, range: run)
            guard let focus = focusedRange else { continue }
            let outside = [
                NSIntersectionRange(run, NSRange(location: 0, length: focus.location)),
                NSIntersectionRange(run, NSRange(location: NSMaxRange(focus), length: max(0, length - NSMaxRange(focus)))),
            ]
            for part in outside where part.length > 0 {
                storage.addAttribute(.foregroundColor, value: palette.focusDimmed, range: part)
            }
        }
        storage.endEditing()
        isApplyingStyles = false
    }

    // MARK: Word count

    private func updateWordCount(after delay: TimeInterval) {
        wordCountWork?.cancel()
        guard let textView else { return }
        let text = textView.string
        let work = DispatchWorkItem { [weak self] in
            self?.workQueue.async {
                let counts = TextStatistics.counts(text)
                DispatchQueue.main.async { self?.counts = counts }
            }
        }
        wordCountWork = work
        DispatchQueue.main.asyncAfter(deadline: .now() + delay, execute: work)
    }
}

extension NSTextContentManager {
    /// The text range for a UTF-16 range of the document.
    func genkoTextRange(for range: NSRange) -> NSTextRange? {
        guard let start = location(documentRange.location, offsetBy: range.location),
              let end = location(start, offsetBy: range.length) else { return nil }
        return NSTextRange(location: start, end: end)
    }
}
