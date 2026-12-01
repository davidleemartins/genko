import SwiftUI

/// Shows an AppKit view that lives longer than the SwiftUI view showing it.
///
/// The editor and the preview are made once per window and moved between
/// layouts. Each placement wraps the view in a fresh container, and the view is
/// only taken out of a container that still holds it, so a late teardown can't
/// pull it out of its new home.
struct HostedView: NSViewRepresentable {
    let view: NSView

    func makeNSView(context: Context) -> NSView {
        let container = NSView()
        Self.place(view, in: container)
        return container
    }

    func updateNSView(_ container: NSView, context: Context) {
        if view.superview !== container {
            Self.place(view, in: container)
        }
    }

    static func dismantleNSView(_ container: NSView, coordinator: ()) {
        for subview in container.subviews {
            subview.removeFromSuperview()
        }
    }

    static func place(_ view: NSView, in container: NSView) {
        view.removeFromSuperview()
        view.frame = container.bounds
        view.autoresizingMask = [.width, .height]
        container.addSubview(view)
    }
}
