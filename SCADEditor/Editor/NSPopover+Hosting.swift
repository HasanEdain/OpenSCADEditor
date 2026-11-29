import AppKit
import SwiftUI

extension NSPopover {

    /// Hosts `content`, sized to it before the popover shows. Left to size
    /// itself after showing, the SwiftUI content measured larger first: the
    /// popover was placed for that size and kept its top edge as it shrank,
    /// so a note at a caret near the window's bottom showed about 285 pt above it.
    func host<Content: View>(_ content: Content) {
        let controller = NSHostingController(rootView: content)
        controller.sizingOptions = .preferredContentSize
        contentSize = controller.sizeThatFits(in: CGSize(width: CGFloat.greatestFiniteMagnitude,
                                                         height: CGFloat.greatestFiniteMagnitude))
        contentViewController = controller
    }
}
