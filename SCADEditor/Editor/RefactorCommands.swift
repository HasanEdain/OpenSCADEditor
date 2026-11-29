import AppKit
import SwiftUI

/// The Refactor menu, sent to the focused editor: Rename… (⌃⌘R).
struct RefactorCommands: Commands {

    static let renameTitle = "Rename…"

    var body: some Commands {
        CommandMenu("Refactor") {
            Button(Self.renameTitle) {
                MenuAction.send(#selector(SourceNSTextView.renameSymbol(_:)), tag: 0, to: nil, title: Self.renameTitle,
                                inWindow: NSApp.keyWindow)
            }
            .keyboardShortcut("r", modifiers: [.control, .command])
        }
    }
}
