# Genko

**原稿** (genkō): Japanese for "manuscript"

A distraction-free Markdown editor for macOS, built natively in Swift. Write in a calm editor that styles Markdown as you type, see a live preview beside it, and export to HTML, PDF or Word.

**Status:** alpha · **Requires:** macOS 14 or later (tested on macOS 27) · **License:** MIT

> ⚠️ **Alpha software.** Bugs are expected, and settings may change between versions without notice. Don't rely on Genko as the only copy of anything important. Keep backups.

![Genko with a document in the editor and its live preview beside it](docs/images/editor-and-preview.png)

## Features

- **Styled source.** Headings, emphasis, links, lists, quotes and code are styled as you type, and the Markdown stays visible and editable.
- **Live preview.** Side by side, preview only, or in its own window, scrolling along with the editor.
- **Math.** `$x^2$` in a line or `$$ … $$` on its own line, laid out with KaTeX.
- **GitHub-style extras.** Tables, task lists, strikethrough and automatic links.
- **Focus mode** (⇧⌘F). Dims everything but the sentence or paragraph you're writing, and hides the preview.
- **Typewriter scrolling** (⇧⌘T). Keeps the line you're typing near the middle of the window.
- **Draft Mode** (⇧⌘D). Lets you only add text, so you keep writing instead of editing.
- **Formatting help.** A Format menu and toolbar with shortcuts, a table helper, and a Markdown cheat sheet in the Help menu.
- **Statistics.** Words, characters, sentences, paragraphs or reading time in the status bar.
- **Themes.** Light, Dark, Sepia, or match the system.
- **Settings.** Font, size, line width, how strongly focus mode dims the rest, and more.
- **Export and print.** HTML, PDF, Word, RTF and OpenDocument, plus Print and Copy as HTML or Rich Text.

<p align="center">
  <img src="docs/images/focus-mode-dark.png" width="49%" alt="Focus mode in the Dark theme, with every paragraph but the current one dimmed">
  <img src="docs/images/editor-sepia.png" width="49%" alt="The editor in the Sepia theme">
</p>
<p align="center"><em>Focus mode in Dark, and the editor in Sepia.</em></p>

## Installing

Download the latest alpha from [Releases](https://github.com/davidleemartins/genko/releases), unzip it and move Genko to Applications.

The builds aren't signed, so the first time you open Genko, macOS will block it. Go to **System Settings → Privacy & Security** and click **Open Anyway**.

## Known limitations

- **HTML export links pictures.** Pictures stay at their own paths instead of being built into the page, so keep them beside the exported file.
- **Word, RTF and OpenDocument export keep basic formatting only.** Pictures are left out, and math is shown as its TeX source.
- **Font settings change the editor only.** The font, size and line width in Settings don't change the preview or exports, which keep Genko's own type.

## Building from source

Genko's Xcode project is generated from `project.yml` with [XcodeGen](https://github.com/yonaskolb/XcodeGen), so it isn't checked in.

```sh
brew install xcodegen
xcodegen generate
open Genko.xcodeproj
```

The app's pure logic lives in the `GenkoCore` Swift package. Run its tests with `swift test` in `Packages/GenkoCore`.

Every push is built and tested on a macOS runner in GitHub Actions, and each run uploads the built app as an artifact.

## About

Inspired by GNOME's [Apostrophe](https://apps.gnome.org/Apostrophe/). Genko is an independent app and shares no code with it.

Built largely with Claude (Anthropic's AI) under David's direction.

## License

MIT. See [LICENSE](LICENSE). Third-party components and their licenses are listed in [ACKNOWLEDGMENTS.md](ACKNOWLEDGMENTS.md).
