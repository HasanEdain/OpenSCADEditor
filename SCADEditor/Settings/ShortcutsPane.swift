import SwiftUI

/// The Shortcuts tab's content: how to change a key, a button opening
/// System Settings, and every command with the key it has now.
struct ShortcutsPane: View {

    let groups: [ShortcutGroup]

    static let steps = """
        To change a shortcut, open System Settings, choose Keyboard, click Keyboard Shortcuts…, \
        and choose App Shortcuts. Click +, choose SCADEditor, type the command's name exactly as \
        it is shown here, and press the keys you want.
        """

    var body: some View {
        Form {
            Section {
                Text(Self.steps)
                    .textSelection(.enabled)
                Button("Open System Settings") { SystemSettingsApp.open() }
            }
            ForEach(groups, id: \.name) { group in
                ShortcutGroupSection(group: group)
            }
        }
        .formStyle(.grouped)
    }
}

#Preview("Keys as the app has them") {
    ShortcutsPane(groups: ShortcutCatalog.groups(in: nil).map { group in
        group.name == ShortcutCatalog.fixedName ? group : ShortcutGroup(name: group.name, entries: group.entries.map {
            ShortcutEntry(title: $0.title, keys: "⌥⌘I", kind: .command)
        })
    })
}

#Preview("A command with no key, and one the menus lost") {
    ShortcutsPane(groups: [
        ShortcutGroup(name: "Refactor", entries: [
            ShortcutEntry(title: "Rename Symbol…", keys: "⌃⌘R", kind: .command),
            ShortcutEntry(title: "Extract…", keys: nil, kind: .command),
            ShortcutEntry(title: "Inline", keys: nil, kind: .missing),
        ]),
        ShortcutGroup(name: ShortcutCatalog.fixedName, entries: ShortcutCatalog.fixed),
    ])
}
