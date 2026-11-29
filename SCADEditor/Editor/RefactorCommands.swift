import AppKit
import SwiftUI

/// The Refactor menu, sent to the focused editor: Rename… (⌃⌘R) and Extract… (⌥⌘E).
struct RefactorCommands: Commands {

    static let renameTitle = "Rename…"
    static let extractTitle = "Extract…"

    var body: some Commands {
        CommandMenu("Refactor") {
            Button(Self.renameTitle) {
                MenuAction.send(#selector(SourceNSTextView.renameSymbol(_:)), tag: 0, to: nil, title: Self.renameTitle,
                                inWindow: NSApp.keyWindow)
            }
            .keyboardShortcut("r", modifiers: [.control, .command])
            Button(Self.extractTitle) {
                MenuAction.send(#selector(SourceNSTextView.extractSelection(_:)), tag: 0, to: nil, title: Self.extractTitle,
                                inWindow: NSApp.keyWindow)
            }
            .keyboardShortcut("e", modifiers: [.option, .command])
        }
    }
}
