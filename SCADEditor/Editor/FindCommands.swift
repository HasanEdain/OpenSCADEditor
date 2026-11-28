import SwiftUI

/// The Edit menu's Find submenu, after the pasteboard commands: each
/// `FindCommand` with its key, sent to the focused editor's find bar.
struct FindCommands: Commands {

    var body: some Commands {
        CommandGroup(after: .pasteboard) {
            Divider()
            Menu("Find") {
                ForEach(FindCommand.allCases, id: \.self) { command in
                    Button(command.title) { command.perform() }
                        .keyboardShortcut(command.key, modifiers: command.modifiers)
                }
            }
        }
    }
}
