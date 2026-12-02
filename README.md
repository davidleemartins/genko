# Genko

**原稿**: Japanese for "manuscript"

> ⚠️ **Alpha software.** Genko is in early development. Features are missing, bugs are expected, and settings may change between versions without notice. Don't rely on it as the only copy of anything important. Keep backups.

A distraction-free Markdown editor for macOS, built natively in Swift. Write in a calm, focused editor that styles Markdown as you type, see a live preview side by side, and export to HTML, PDF or basic Word documents.

**Status:** alpha · **Requires:** macOS 14 or later (tested on macOS 27) · **License:** MIT

## About

Inspired by GNOME's [Apostrophe](https://apps.gnome.org/Apostrophe/). Genko is an independent app and shares no code with it.

Built largely with Claude (Anthropic's AI) under the author's direction.

## Installing

Download the latest alpha from [Releases](https://github.com/davidleemartins/genko/releases), unzip it and move Genko to Applications.

The builds aren't signed, so the first time you open Genko, macOS will block it. Go to **System Settings → Privacy & Security** and click **Open Anyway**.

## Known limitations

- **HTML export links pictures.** Pictures stay at their own paths instead of being built into the page, so keep them beside the exported file.
- **Word, RTF and OpenDocument export, and Copy as Rich Text, keep basic formatting only.** Pictures are left out, and math is shown as its TeX source.
- **Font settings change the editor only.** The font, size and line width in Settings don't change the preview or exports, which keep Genko's own type.

## Building from source

Genko's Xcode project is generated from `project.yml` with [XcodeGen](https://github.com/yonaskolb/XcodeGen), so it isn't checked in.

```sh
brew install xcodegen
xcodegen generate
open Genko.xcodeproj
```

The app's pure logic lives in the `GenkoCore` Swift package. Run its tests with `swift test` in `Packages/GenkoCore`.

Every push is built and tested on a macOS runner in GitHub Actions. Each run uploads the built app as an artifact.

## License

MIT. See [LICENSE](LICENSE). Third-party components and their licenses are listed in [ACKNOWLEDGMENTS.md](ACKNOWLEDGMENTS.md).
