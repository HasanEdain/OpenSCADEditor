import AppKit
import Testing
@testable import SCADEditor

/// The Shortcuts tab's list: every command the app gives a shortcut, with
/// the key the menus show for it now, then the keys the editor reads itself.
@MainActor
@Suite("Shortcuts — the commands and their keys")
struct ShortcutCatalogTests {

    @Test(arguments: [
        ("i", NSEvent.ModifierFlags([.option, .command]), "⌥⌘I"),
        ("\u{1b}", NSEvent.ModifierFlags.option, "⌥⎋"),
        (String(UnicodeScalar(UInt16(NSLeftArrowFunctionKey)).map(Character.init) ?? " "),
         NSEvent.ModifierFlags([.command, .option, .shift]), "⌥⇧⌘←"),
        ("6", NSEvent.ModifierFlags.control, "⌃6"),
        ("f", NSEvent.ModifierFlags([.command, .control, .option, .shift]), "⌃⌥⇧⌘F"),
        ("G", NSEvent.ModifierFlags([.command, .shift]), "⇧⌘G"),
        ("é", NSEvent.ModifierFlags.command, "⌘É"),
        ("k", NSEvent.ModifierFlags(), "K"),
    ])
    func keysAreWrittenAsTheMenusShowThem(_ key: String, _ modifiers: NSEvent.ModifierFlags, _ text: String) {
        #expect(KeyEquivalentText.text(key: key, modifiers: modifiers) == text)
    }

    @Test(arguments: ["", "ab"])
    func noSingleKeyIsNoShortcut(_ key: String) {
        #expect(KeyEquivalentText.text(key: key, modifiers: .command) == nil)
    }

    /// Read from the app's own menus: every command is there, with its key.
    @Test func theAppsMenusGiveEachCommandItsKey() throws {
        let groups = ShortcutCatalog.groups(in: NSApp.mainMenu)
        #expect(groups.map(\.name) == ["Find", "Completion", "Folding", "Navigate", "Refactor", "Model",
                                    ShortcutCatalog.fixedName])
        let entries = groups.flatMap(\.entries)
        #expect(!entries.contains { $0.kind == .missing }, "\(entries.filter { $0.kind == .missing })")
        let keys = Dictionary(entries.filter { $0.kind == .command }.map { ($0.title, $0.keys) }, uniquingKeysWith: { a, _ in a })
        #expect(keys[RefactorCommands.inlineTitle] == "⌥⌘I")
        #expect(keys[RefactorCommands.renameTitle] == "⌃⌘R")
        #expect(keys[CompletionCommands.title] == "⌥⎋")
        #expect(keys[NavigateCommands.backTitle] == "⌃⌘←")
        #expect(keys[FoldCommand.foldAll.title] == "⌥⇧⌘←")
        #expect(keys[FindCommand.find.title] == "⌘F")
        #expect(keys[RenderControls.title] == "F6")
        #expect(groups.last?.entries == ShortcutCatalog.fixed)
    }

    /// A key changed in App Shortcuts is a changed menu item: it shows.
    @Test func aChangedKeyShows() throws {
        let menu = menu(titled: "Refactor", items: [(RefactorCommands.inlineTitle, "k", [.command, .control])])
        let refactor = try #require(ShortcutCatalog.groups(in: menu).first { $0.name == "Refactor" })
        #expect(refactor.entries.first { $0.title == RefactorCommands.inlineTitle }?.keys == "⌃⌘K")
    }

    /// A command the menus don't hold is shown as missing, never as having no key.
    @Test func aCommandTheMenusLackIsMissing() throws {
        let menu = menu(titled: "Refactor", items: [(RefactorCommands.renameTitle, "", [])])
        let refactor = try #require(ShortcutCatalog.groups(in: menu).first { $0.name == "Refactor" })
        #expect(refactor.entries.map(\.kind) == [.command, .missing, .missing, .missing])
        #expect(refactor.entries.first?.keys == nil)                            // in the menus, with no key
        #expect(ShortcutCatalog.groups(in: nil).dropLast().allSatisfy { $0.entries.allSatisfy { $0.kind == .missing } })
    }

    /// A main menu holding one top-level menu of `items`.
    private func menu(titled title: String, items: [(String, String, NSEvent.ModifierFlags)]) -> NSMenu {
        let submenu = NSMenu(title: title)
        for (name, key, modifiers) in items {
            let item = NSMenuItem(title: name, action: nil, keyEquivalent: key)
            item.keyEquivalentModifierMask = modifiers
            submenu.addItem(item)
        }
        let top = NSMenuItem(title: title, action: nil, keyEquivalent: "")
        top.submenu = submenu
        let main = NSMenu(title: "Main")
        main.addItem(top)
        return main
    }
}
