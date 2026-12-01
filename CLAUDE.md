# Genko — rules for Claude

Genko is a distraction-free Markdown editor for macOS, written in Swift. The product spec is in
`docs/SPEC.md`. It is the source of truth for scope and technical decisions.

## Clean room (non-negotiable)

- Never open, clone, fetch, search or read Apostrophe's source code or packaging. That includes
  gitlab.gnome.org/World/apostrophe, its mirrors and forks, its Flathub manifest, and distro
  packages of it.
- Never copy or recreate Apostrophe's CSS, templates, icons, UI strings or translations.
- If the spec leaves something open, design it yourself. Do not look up how Apostrophe handles it.
- Write all CSS, HTML templates, icons and UI text from scratch.

## Licensing

- Genko is MIT. Only add dependencies with permissive licenses (MIT, BSD, Apache 2.0, ISC,
  zlib). No GPL or LGPL, and no pandoc.
- Fonts may also use the SIL Open Font License 1.1 (OFL-1.1). Bundle them unmodified, with the
  license text beside them. This exception is for fonts only, not code.
- Record every bundled third-party component in `ACKNOWLEDGMENTS.md` with its license text.

## Environment and building

- Your workspace is probably Linux without Xcode. You cannot build or run the macOS app
  locally. GitHub Actions on a macOS runner is the build machine.
- Pure logic belongs in the `GenkoCore` Swift package. If a Swift toolchain is available
  locally, run `swift build` and `swift test` for it before pushing. If not, rely on CI.
- The Xcode project is generated with XcodeGen from `project.yml`. Never commit
  `*.xcodeproj`.
- Never claim something works unless CI built it and the tests passed. Report what CI showed.

## Git workflow

- Work on feature branches (`m1-editor`, `m2-preview`, …). Open a pull request for each
  milestone. Do not merge to `main` yourself unless David says to.
- Commit in small, logical steps with clear messages.
- Every PR must pass the macOS CI workflow before you call it ready.

## Communicating with David

- He tests builds on his Mac and judges how they feel. When a build is ready, tell him:
  1. where to download it,
  2. what changed,
  3. what to try (a short checklist),
  4. known issues.
- Stop and ask when a decision is hard to reverse or the spec is genuinely ambiguous about
  user-facing behavior. Otherwise make a reasonable choice and note it in the PR description.
