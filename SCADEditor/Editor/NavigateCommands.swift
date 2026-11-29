import AppKit
import SwiftUI

/// The Navigate menu: Show Definitions (⌃6) lists the file's definitions
/// at the caret, as the toolbar's symbol menu does, sent to the focused editor.
struct NavigateCommands: Commands {

    static let title = "Show Definitions"

    var body: some Commands {
        CommandMenu("Navigate") {
            Button(Self.title) { Self.showDefinitions() }
                .keyboardShortcut("6", modifiers: .control)
        }
    }

    @MainActor
    @discardableResult
    static func showDefinitions(to target: AnyObject? = nil, inWindow window: NSWindow? = NSApp.keyWindow) -> Bool {
        MenuAction.send(#selector(SourceNSTextView.showDefinitions(_:)), tag: 0, to: target, title: title, inWindow: window)
    }
}
