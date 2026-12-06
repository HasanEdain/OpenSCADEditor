import AppKit
import SwiftUI

/// The Refactor menu, sent to the focused editor: Rename Symbol… (⌃⌘R), Extract… (⌥⌘E), Inline (⌥⌘I)
/// and Surround With… (⌃⌥⌘S).
struct RefactorCommands: Commands {

    /// Apart from File › Rename… (the document's), so App Shortcuts can tell them apart by title.
    static let renameTitle = "Rename Symbol…"
    static let extractTitle = "Extract…"
    static let inlineTitle = "Inline"
    static let surroundTitle = "Surround With…"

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
            Button(Self.inlineTitle) {
                MenuAction.send(#selector(SourceNSTextView.inlineVariable(_:)), tag: 0, to: nil, title: Self.inlineTitle,
                                inWindow: NSApp.keyWindow)
            }
            .keyboardShortcut("i", modifiers: [.option, .command])
            Button(Self.surroundTitle) {
                MenuAction.send(#selector(SourceNSTextView.surroundWith(_:)), tag: 0, to: nil, title: Self.surroundTitle,
                                inWindow: NSApp.keyWindow)
            }
            .keyboardShortcut("s", modifiers: [.control, .option, .command])
        }
    }
}
