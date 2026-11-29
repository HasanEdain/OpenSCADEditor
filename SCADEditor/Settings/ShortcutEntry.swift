import Foundation

/// One command in the Shortcuts tab: its title and the key it has now, as
/// the menus show it (`nil` when it has none); or a key the editor reads
/// itself, which App Shortcuts can't change.
nonisolated struct ShortcutEntry: Hashable, Sendable {

    enum Kind: Hashable, Sendable {
        /// A menu item: App Shortcuts can change its key, by its title.
        case command
        /// A key the editor reads itself, not a menu item.
        case fixed
        /// A command the menus don't hold: a fault, logged.
        case missing
    }

    let title: String
    let keys: String?
    let kind: Kind
}
