import SwiftUI

/// One menu's commands in the Shortcuts tab, each with its key; a fixed
/// key says App Shortcuts can't change it.
struct ShortcutGroupSection: View {

    let group: ShortcutGroup

    var body: some View {
        Section {
            ForEach(group.entries, id: \.self) { entry in
                LabeledContent(entry.title) {
                    Text(Self.keys(for: entry))
                        .monospaced(entry.kind != .missing && entry.keys != nil)
                        .foregroundStyle(entry.kind == .missing ? .red : .secondary)
                        .textSelection(.enabled)
                }
            }
        } header: {
            Text(group.name)
        } footer: {
            if group.name == ShortcutCatalog.fixedName {
                Text("These keys are read by the editor itself, so App Shortcuts can't change them.")
                    .font(.footnote)
                    .foregroundStyle(.secondary)
            }
        }
    }

    private static func keys(for entry: ShortcutEntry) -> String {
        switch entry.kind {
        case .missing: "Not in the menus"
        case .command, .fixed: entry.keys ?? "None"
        }
    }
}

#Preview("A menu's commands") {
    Form {
        ShortcutGroupSection(group: ShortcutGroup(name: "Navigate", entries: [
            ShortcutEntry(title: "Show Definitions", keys: "⌃6", kind: .command),
            ShortcutEntry(title: "Jump to Definition", keys: "⌃⌘J", kind: .command),
            ShortcutEntry(title: "Go Back", keys: nil, kind: .command),
        ]))
    }
    .formStyle(.grouped)
}

#Preview("Fixed keys") {
    Form {
        ShortcutGroupSection(group: ShortcutGroup(name: ShortcutCatalog.fixedName, entries: ShortcutCatalog.fixed))
    }
    .formStyle(.grouped)
}
