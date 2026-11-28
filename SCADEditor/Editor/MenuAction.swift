import AppKit
import os

/// Sends a menu command's action to `target`, or to the focused responder
/// when `nil`, as a menu item tagged `tag` would. Who takes it is found
/// first: sent to an explicit target that can't take it, `sendAction`
/// raises rather than returning `false`. A command for the window's text
/// (`inWindow`) that nothing focused takes, as when the find bar's field
/// has focus, goes to the first view in `window` that takes it. With no
/// taker it logs and does nothing (`false`).
@MainActor
enum MenuAction {

    private static let logger = Logger(subsystem: "com.npcdevelopment.scadeditor", category: "editor")

    @discardableResult
    static func send(_ selector: Selector, tag: Int, to target: AnyObject?, title: String,
                     inWindow window: NSWindow? = nil) -> Bool {
        let sender = NSMenuItem()
        sender.tag = tag
        let receiver: Any? = if let target {
            target.responds(to: selector) ? target : nil
        } else {
            NSApp.target(forAction: selector, to: nil, from: sender)
                ?? window?.contentView.flatMap { firstView(in: $0, responding: selector) }
        }
        guard let receiver else {
            logger.notice("\(title, privacy: .public) found nothing to act on: no text view has focus")
            return false
        }
        return NSApp.sendAction(selector, to: receiver, from: sender)
    }

    /// The first view under `view`, itself included, that takes `selector`.
    static func firstView(in view: NSView, responding selector: Selector) -> NSView? {
        if view.responds(to: selector) { return view }
        for subview in view.subviews {
            if let found = firstView(in: subview, responding: selector) { return found }
        }
        return nil
    }
}
