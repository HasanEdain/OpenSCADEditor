import Foundation

/// The commands of one menu in the Shortcuts tab, in the menu's order, or
/// the editor's fixed keys.
nonisolated struct ShortcutGroup: Hashable, Sendable {
    let name: String
    let entries: [ShortcutEntry]
}
