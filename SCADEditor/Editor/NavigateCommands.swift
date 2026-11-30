import AppKit
import SwiftUI

/// The Navigate menu, sent to the focused editor: Show Definitions (⌃6)
/// lists the file's definitions at the caret, as the toolbar's symbol menu
/// does; Jump to Definition (⌃⌘J) goes to what the name at the caret
/// means; Go Back (⌃⌘←) returns to where the last jump left from.
struct NavigateCommands: Commands {

    static let title = "Show Definitions"
    static let jumpTitle = "Jump to Definition"
    static let backTitle = "Go Back"

    @MainActor
    private static func send(_ selector: Selector, _ title: String) {
        MenuAction.send(selector, tag: 0, to: nil, title: title, inWindow: NSApp.keyWindow)
    }

    var body: some Commands {
        CommandMenu("Navigate") {
            Button(Self.title) { Self.showDefinitions() }
                .keyboardShortcut("6", modifiers: .control)
            Divider()
            Button(Self.jumpTitle) { Self.send(#selector(SourceNSTextView.jumpToDefinition(_:)), Self.jumpTitle) }
                .keyboardShortcut("j", modifiers: [.control, .command])
            Button(Self.backTitle) { Self.send(#selector(SourceNSTextView.goBack(_:)), Self.backTitle) }
                .keyboardShortcut(.leftArrow, modifiers: [.control, .command])
        }
    }

    /// `window` defaults to the key window, read here rather than as the
    /// default argument, which Swift evaluates outside the main actor.
    @MainActor
    @discardableResult
    static func showDefinitions(to target: AnyObject? = nil, inWindow window: NSWindow? = nil) -> Bool {
        MenuAction.send(#selector(SourceNSTextView.showDefinitions(_:)), tag: 0, to: target, title: title,
                        inWindow: window ?? NSApp.keyWindow)
    }
}
