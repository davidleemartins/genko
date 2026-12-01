import SwiftUI

/// The editor and preview side by side, with a divider that can be dragged.
///
/// Both views outlive this one (see ``HostedView``). The divider's position is
/// kept as a fraction of the width and restored the next time.
struct SplitHost: NSViewRepresentable {
    let left: NSView
    let right: NSView

    static let fractionKey = "previewSplitFraction"

    func makeCoordinator() -> Coordinator { Coordinator() }

    func makeNSView(context: Context) -> NSSplitView {
        let split = NSSplitView()
        split.isVertical = true
        split.dividerStyle = .thin
        split.delegate = context.coordinator
        split.setAccessibilityIdentifier("preview-split")
        let leftContainer = NSView()
        let rightContainer = NSView()
        split.addArrangedSubview(leftContainer)
        split.addArrangedSubview(rightContainer)
        HostedView.place(left, in: leftContainer)
        HostedView.place(right, in: rightContainer)
        context.coordinator.split = split
        context.coordinator.restoreDivider()
        return split
    }

    func updateNSView(_ split: NSSplitView, context: Context) {
        let containers = split.arrangedSubviews
        guard containers.count == 2 else { return }
        if left.superview !== containers[0] { HostedView.place(left, in: containers[0]) }
        if right.superview !== containers[1] { HostedView.place(right, in: containers[1]) }
    }

    static func dismantleNSView(_ split: NSSplitView, coordinator: Coordinator) {
        coordinator.split = nil
        for container in split.arrangedSubviews {
            for subview in container.subviews {
                subview.removeFromSuperview()
            }
        }
    }

    final class Coordinator: NSObject, NSSplitViewDelegate {
        weak var split: NSSplitView?
        private var restoring = true

        var savedFraction: Double {
            let value = UserDefaults.standard.double(forKey: SplitHost.fractionKey)
            return value > 0.15 && value < 0.85 ? value : 0.5
        }

        /// Puts the divider back where it was, once the split view has a width.
        func restoreDivider() {
            DispatchQueue.main.async { [weak self] in
                guard let self, let split = self.split else { return }
                if split.bounds.width > 0 {
                    split.setPosition(split.bounds.width * self.savedFraction, ofDividerAt: 0)
                }
                self.restoring = false
            }
        }

        func splitView(_ splitView: NSSplitView, constrainMinCoordinate proposed: CGFloat, ofSubviewAt index: Int) -> CGFloat {
            max(proposed, 240)
        }

        func splitView(_ splitView: NSSplitView, constrainMaxCoordinate proposed: CGFloat, ofSubviewAt index: Int) -> CGFloat {
            min(proposed, splitView.bounds.width - 240)
        }

        func splitView(_ splitView: NSSplitView, resizeSubviewsWithOldSize oldSize: NSSize) {
            // Keep the divider at the same fraction when the window resizes.
            let fraction = oldSize.width > 0 ? splitView.arrangedSubviews[0].frame.width / oldSize.width : savedFraction
            splitView.adjustSubviews()
            if splitView.bounds.width > 0, fraction > 0 {
                splitView.setPosition(splitView.bounds.width * fraction, ofDividerAt: 0)
            }
        }

        func splitViewDidResizeSubviews(_ notification: Notification) {
            guard !restoring, let split = notification.object as? NSSplitView, split.bounds.width > 0,
                  let first = split.arrangedSubviews.first else { return }
            let fraction = first.frame.width / split.bounds.width
            if fraction > 0.15 && fraction < 0.85 {
                UserDefaults.standard.set(Double(fraction), forKey: SplitHost.fractionKey)
            }
        }
    }
}
