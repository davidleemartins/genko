# Genko — Product Specification (v0.1, alpha)

## Provenance (clean room)

This specification was written from user-facing information only: Apostrophe's public
app page on apps.gnome.org (feature list and screenshot captions) and general knowledge of
distraction-free Markdown editors. No Apostrophe source code, stylesheets, icons, UI strings,
translations or templates were used, and none may be used to build Genko.

Genko is an independent app. Wherever this spec leaves a detail open, decide it yourself.
Do not look up how Apostrophe does it.

## Product

A distraction-free Markdown editor for macOS, built natively in Swift.

- **Name:** Genko (no accent in any identifier). The About window and README show 原稿 with "manuscript".
- **Bundle ID:** `com.davidleemartins.genko`
- **License:** MIT
- **Minimum macOS:** 14 (Sonoma)
- **Version:** 0.1.0-alpha. Stay on 0.x and tag pre-releases like `v0.1.0-alpha`.
- **Distribution:** unsigned builds from GitHub Actions. Mac App Store compatibility should stay possible, so use no GPL dependencies.

## Principles

1. **Writing first.** The window is quiet. Controls show up when they're needed and stay out of the way otherwise.
2. **Plain files.** Documents are ordinary `.md` files on disk. There's no library or database.
3. **Native.** Use AppKit text editing, standard macOS menus and shortcuts, and follow system appearance.
4. **Fast.** Typing must never lag, including in long documents of 50,000+ words.

## Technology (decided)

| Area | Choice |
|---|---|
| App structure | SwiftUI `DocumentGroup`, a document-based app |
| Editor | AppKit `NSTextView` (TextKit 2), wrapped with `NSViewRepresentable` |
| Parsing | `swift-markdown` (Apple, built on cmark-gfm) |
| Preview HTML | cmark-gfm's HTML renderer, with source-position attributes for scroll sync |
| Preview | `WKWebView` with Genko's own HTML template and CSS |
| Math | KaTeX (MIT), bundled locally, preview only |
| Export | Native only. See Export. |
| Project generation | XcodeGen (`project.yml`). Don't commit the `.xcodeproj`. |
| Pure logic | A local Swift package, `GenkoCore`, with unit tests |

**Not allowed:** pandoc, the third-party DocX library, any GPL or LGPL code, and anything from Apostrophe.

**Markdown flavor:** GitHub-flavored. That covers CommonMark plus tables, task lists, strikethrough, autolinks and footnotes. Pandoc-only syntax like citations and definition lists is not supported.

## Features by milestone

### M1: Document app and editor
- Open, save, save as, revert, recent files, autosave and file versions through `DocumentGroup`. File types are `.md`, `.markdown` and `.txt`.
- An editor with a comfortable writing column: a centered, readable line length (about 70–80 characters) and generous margins.
- **Live Markdown styling** as you type:
  - Headings render larger, according to their level.
  - Bold, italic, strikethrough, inline code, links, block quotes, lists and code blocks are styled.
  - Syntax marks (`#`, `*`, `_`, `` ` ``, `>`, link brackets) are dimmed, not hidden.
  - Re-style only the edited paragraphs, after a short pause in typing. Never re-style the whole document on each keystroke.
- System spell and grammar checking, on by default, with menu toggles.
- Find and replace through `NSTextFinder`.
- Standard Format menu items with shortcuts: bold ⌘B, italic ⌘I, link ⌘K, heading levels, code, quote, bulleted list, numbered list.
- Light and dark appearance following the system setting, plus a sepia theme you can pick.
- A status area showing the word count. It can be hidden.

### M2: Live preview
- A preview toggle (⌘P is taken by Print, so pick a free shortcut) with three layouts:
  - **side by side** (draggable divider)
  - **preview only**
  - **separate window**
- The preview updates after a short pause in typing. Update the page content through JavaScript instead of reloading it, so it doesn't flicker or lose its scroll position.
- **Scroll sync:** the preview follows the editor's visible position, using cmark source-position data.
- **Local images:** relative image paths load from the document's folder.
- **Math:** `$…$` and `$$…$$` render with KaTeX.
- Preview themes match the editor's light, dark and sepia themes.

### M3: Writing features
- **Focus mode:** dims all text except the current sentence or paragraph (configurable) and hides window chrome.
- **Typewriter scrolling:** keeps the line being edited near the vertical center. Optional.
- **Statistics:** characters, words, sentences, paragraphs and reading time, with a selectable stat in the status area and full details in a popover.
- **Formatting toolbar or popover:** insert elements, including a table-insertion helper that asks for rows and columns.
- **Full screen** that works well with focus mode.

### M4: Export
- **HTML:** a standalone file from the preview template with embedded CSS.
- **PDF:** printed from the preview with `NSPrintOperation`, split into proper pages, not one long page.
- **DOCX, RTF, ODT:** through `NSAttributedString` document export, labeled "basic formatting" in the UI.
- **Copy as HTML and copy as rich text.**

### M5: Polish
- A Settings window for font, size, line width, theme, spell check, focus mode style, typewriter mode and preview layout.
- An About window with 原稿 / "manuscript", the version, the license, and acknowledgments for KaTeX, swift-markdown and cmark-gfm.
- An app icon (an original design), a Help menu with a Markdown cheat sheet, and VoiceOver labels.
- **Draft Mode** (added by David, Dec 2026): View → Draft Mode lets you only add text. Delete, Cut, Undo and typing over a selection do nothing while it's on, and the status bar says Draft Mode. Turning it off changes nothing in the text. Designed for Genko, not copied from another app.
- Settings also chooses how strongly focus mode dims the rest of the text.

## Non-goals (for now)
- No iOS version, cloud sync, file library or sidebar, or plugin system.
- No EPUB, LaTeX or slides export.
- No WYSIWYG editing: the source stays visible and is only styled.

## Quality bar
- Unit tests in `GenkoCore` for: the Markdown-to-HTML wrapper, statistics, the scroll-sync line mapping, and table-insertion text.
- No typing lag on a 50,000-word test document. Keep one in `TestFixtures/`.
- Every PR builds and passes tests on the macOS GitHub Actions runner.
