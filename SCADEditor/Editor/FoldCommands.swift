import SwiftUI

/// The View menu's folding commands, each `FoldCommand` with its key, sent
/// to the focused editor.
struct FoldCommands: Commands {

    var body: some Commands {
        CommandGroup(after: .toolbar) {
            Divider()
            ForEach(FoldCommand.allCases, id: \.self) { command in
                Button(command.title) { command.perform() }
                    .keyboardShortcut(command.key, modifiers: command.modifiers)
            }
        }
    }
}
