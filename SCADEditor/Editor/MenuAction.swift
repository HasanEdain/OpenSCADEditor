import AppKit
import os

/// Sends a menu command's action to `target`, or to the focused responder
/// when `nil`, as a menu item tagged `tag` would. Who takes it is found
/// first: sent to an explicit target that can't take it, `sendAction`
/// raises rather than returning `false`. With no taker it logs and does
/// nothing (`false`).
@MainActor
enum MenuAction {

    private static let logger = Logger(subsystem: "com.npcdevelopment.scadeditor", category: "editor")

    @discardableResult
    static func send(_ selector: Selector, tag: Int, to target: AnyObject?, title: String) -> Bool {
        let sender = NSMenuItem()
        sender.tag = tag
        let receiver: Any? = if let target {
            target.responds(to: selector) ? target : nil
        } else {
            NSApp.target(forAction: selector, to: nil, from: sender)
        }
        guard let receiver else {
            logger.notice("\(title, privacy: .public) found nothing to act on: no text view has focus")
            return false
        }
        return NSApp.sendAction(selector, to: receiver, from: sender)
    }
}
