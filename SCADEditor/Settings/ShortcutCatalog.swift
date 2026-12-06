import AppKit
import os

/// The commands the app gives a shortcut, each with the key the menus show
/// for it now: a key changed in App Shortcuts shows, as nothing is kept
/// here (`ENGINEERING_LOCAL.md`). A command joins by being listed in
/// `commands`; then the keys the editor reads itself, which aren't menu items.
@MainActor
enum ShortcutCatalog {

    /// A group's name, the top-level menu holding its commands, and their titles.
    private struct Commands {
        let name: String
        let menu: String
        let titles: [String]
    }

    private static let commands: [Commands] = [
        Commands(name: "Find", menu: "Edit", titles: FindCommand.allCases.map(\.title)),
        Commands(name: "Completion", menu: "Edit", titles: [CompletionCommands.title]),
        Commands(name: "Folding", menu: "View", titles: FoldCommand.allCases.map(\.title)),
        Commands(name: "Navigate", menu: "Navigate",
                 titles: [NavigateCommands.title, NavigateCommands.jumpTitle, NavigateCommands.backTitle]),
        Commands(name: "Refactor", menu: "Refactor",
                 titles: [RefactorCommands.renameTitle, RefactorCommands.extractTitle, RefactorCommands.inlineTitle,
                          RefactorCommands.surroundTitle]),
        Commands(name: "Model", menu: "Model", titles: [RenderControls.title]),
    ]

    static let fixedName = "In the editor"

    /// Keys the editor reads itself: App Shortcuts can't change them.
    static let fixed: [ShortcutEntry] = [
        ShortcutEntry(title: "Complete", keys: "F5", kind: .fixed),
        ShortcutEntry(title: "Next placeholder", keys: "⇥", kind: .fixed),
        ShortcutEntry(title: "Jump to Definition", keys: "⌘-click", kind: .fixed),
    ]

    private static let logger = Logger(subsystem: "com.npcdevelopment.scadeditor", category: "settings")

    /// Every command's group, read from `menu` (the app's main menu), then the fixed keys.
    static func groups(in menu: NSMenu?) -> [ShortcutGroup] {
        commands.map { group in
            let top = menu?.items.first { $0.title == group.menu }?.submenu
            return ShortcutGroup(name: group.name, entries: group.titles.map { entry(titled: $0, in: top) })
        } + [ShortcutGroup(name: fixedName, entries: fixed)]
    }

    private static func entry(titled title: String, in menu: NSMenu?) -> ShortcutEntry {
        guard let item = menu.flatMap({ item(titled: title, in: $0) }) else {
            logger.error("\(title, privacy: .public) isn't in the menus, so its shortcut can't be shown")
            return ShortcutEntry(title: title, keys: nil, kind: .missing)
        }
        let keys = KeyEquivalentText.text(key: item.keyEquivalent, modifiers: item.keyEquivalentModifierMask)
        return ShortcutEntry(title: title, keys: keys, kind: .command)
    }

    /// The item titled `title` in `menu` or a submenu of it.
    private static func item(titled title: String, in menu: NSMenu) -> NSMenuItem? {
        for item in menu.items {
            if item.title == title { return item }
            if let found = item.submenu.flatMap({ self.item(titled: title, in: $0) }) { return found }
        }
        return nil
    }
}
