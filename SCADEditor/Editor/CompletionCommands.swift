import AppKit
import SwiftUI

/// Edit › Complete (⌥Esc): opens the completion list at the caret of the
/// focused editor, as F5 does through the text system's own key binding.
/// A menu item so App Shortcuts can rebind completion like any command.
struct CompletionCommands: Commands {

    static let title = "Complete"

    var body: some Commands {
        CommandGroup(after: .textEditing) {
            Button(Self.title) { Self.complete() }
                .keyboardShortcut(.escape, modifiers: .option)
        }
    }

    @MainActor
    @discardableResult
    static func complete(to target: AnyObject? = nil, inWindow window: NSWindow? = NSApp.keyWindow) -> Bool {
        MenuAction.send(#selector(NSTextView.complete(_:)), tag: 0, to: target, title: title, inWindow: window)
    }
}
