import AppKit
import SwiftUI

/// Genko → About Genko: the name, 原稿, the version, the license and what Genko uses.
enum AboutWindow {
    private static var window: NSWindow?
    private static var acknowledgments: NSWindow?

    @MainActor
    static func show() {
        if window == nil {
            let window = NSWindow(contentViewController: NSHostingController(rootView: AboutView()))
            window.title = "About Genko"
            window.styleMask = [.titled, .closable]
            window.isReleasedWhenClosed = false
            self.window = window
        }
        if window?.isVisible == false { window?.center() }
        window?.makeKeyAndOrderFront(nil)
    }

    /// The full license texts, from ACKNOWLEDGMENTS.md in the app's resources.
    @MainActor
    static func showAcknowledgments() {
        if acknowledgments == nil {
            let text = Bundle.main.url(forResource: "ACKNOWLEDGMENTS", withExtension: "md")
                .flatMap { try? String(contentsOf: $0, encoding: .utf8) }
                ?? "The acknowledgments are missing from this copy of Genko."
            let (scrollView, textView) = makeReadOnlyText(text)
            textView.setAccessibilityLabel("Acknowledgments")
            let window = NSWindow(contentRect: NSRect(x: 0, y: 0, width: 640, height: 600),
                                  styleMask: [.titled, .closable, .miniaturizable, .resizable],
                                  backing: .buffered, defer: false)
            window.title = "Acknowledgments"
            window.contentView = scrollView
            window.isReleasedWhenClosed = false
            window.setFrameAutosaveName("GenkoAcknowledgments")
            acknowledgments = window
        }
        if acknowledgments?.isVisible == false { acknowledgments?.center() }
        acknowledgments?.makeKeyAndOrderFront(nil)
    }

    private static func makeReadOnlyText(_ text: String) -> (NSScrollView, NSTextView) {
        let scrollView = NSTextView.scrollableTextView()
        let textView = scrollView.documentView as! NSTextView
        textView.isEditable = false
        textView.isSelectable = true
        textView.isRichText = false
        textView.font = .monospacedSystemFont(ofSize: 12, weight: .regular)
        textView.textContainerInset = NSSize(width: 16, height: 16)
        textView.string = text
        return (scrollView, textView)
    }

    /// "Version 0.1.0 (alpha 7)". The part in brackets comes from the release
    /// tag CI builds from, or says which build this is.
    static var versionText: String {
        let info = Bundle.main.infoDictionary ?? [:]
        let version = info["CFBundleShortVersionString"] as? String ?? "0.1.0"
        let release = (info["GenkoReleaseLabel"] as? String).flatMap { $0.isEmpty ? nil : $0 } ?? "development build"
        return "Version \(version) (\(release))"
    }
}

struct AboutView: View {
    private struct Component: Identifiable {
        let name: String
        let license: String
        var id: String { name }
    }

    private let components = [
        Component(name: "swift-markdown", license: "Apache 2.0"),
        Component(name: "cmark-gfm", license: "BSD 2-Clause"),
        Component(name: "KaTeX", license: "MIT, fonts under OFL 1.1"),
    ]

    var body: some View {
        VStack(spacing: 0) {
            Image(nsImage: NSApp.applicationIconImage)
                .resizable()
                .frame(width: 96, height: 96)
                .accessibilityHidden(true)
            Text("原稿")
                .font(.system(size: 34, weight: .semibold))
                .padding(.top, 6)
                .accessibilityLabel("Genkō")
            Text("genkō: manuscript")
                .font(.callout)
                .foregroundStyle(.secondary)
                .italic()
            Text("Genko")
                .font(.title2.weight(.bold))
                .padding(.top, 14)
            Text(AboutWindow.versionText)
                .font(.callout)
                .foregroundStyle(.secondary)
                .textSelection(.enabled)
                .accessibilityIdentifier("aboutVersion")
            Text("A quiet place to write Markdown.")
                .padding(.top, 12)
            Text("Free software under the MIT License.")
                .font(.callout)
                .foregroundStyle(.secondary)
                .padding(.top, 2)

            VStack(alignment: .leading, spacing: 4) {
                Text("Uses").font(.callout.weight(.semibold))
                ForEach(components) { component in
                    (Text(component.name).fontWeight(.medium) + Text(" · \(component.license)").foregroundColor(.secondary))
                        .font(.callout)
                }
            }
            .frame(maxWidth: .infinity, alignment: .leading)
            .padding(12)
            .background(RoundedRectangle(cornerRadius: 8).fill(Color(nsColor: .quaternaryLabelColor).opacity(0.35)))
            .padding(.top, 16)

            Button("Acknowledgments…") { AboutWindow.showAcknowledgments() }
                .padding(.top, 14)
                .accessibilityIdentifier("aboutAcknowledgments")
        }
        .multilineTextAlignment(.center)
        .padding(24)
        .frame(width: 320)
    }
}

/// Puts Genko's own About window in the app menu.
struct GenkoAboutCommands: Commands {
    var body: some Commands {
        CommandGroup(replacing: .appInfo) {
            Button("About Genko") { AboutWindow.show() }
        }
    }
}
