import AppKit
import SwiftUI

/// A command of the Edit menu's Find submenu: its title, its key, and the
/// find bar action it asks of the focused text view. SwiftUI's default Edit
/// menu has no Find, and its `TextEditingCommands` would also bring
/// Substitutions, which could make the editor insert characters the user
/// didn't type; so the app adds only these.
enum FindCommand: CaseIterable {
    case find
    case findAndReplace
    case findNext
    case findPrevious
    case useSelectionForFind

    var title: String {
        switch self {
        case .find: "Find…"
        case .findAndReplace: "Find and Replace…"
        case .findNext: "Find Next"
        case .findPrevious: "Find Previous"
        case .useSelectionForFind: "Use Selection for Find"
        }
    }

    var action: NSTextFinder.Action {
        switch self {
        case .find: .showFindInterface
        case .findAndReplace: .showReplaceInterface
        case .findNext: .nextMatch
        case .findPrevious: .previousMatch
        case .useSelectionForFind: .setSearchString
        }
    }

    var key: KeyEquivalent {
        switch self {
        case .find, .findAndReplace: "f"
        case .findNext, .findPrevious: "g"
        case .useSelectionForFind: "e"
        }
    }

    var modifiers: EventModifiers {
        switch self {
        case .find, .findNext, .useSelectionForFind: .command
        case .findAndReplace: [.command, .option]
        case .findPrevious: [.command, .shift]
        }
    }

    /// Asks `target`, or the focused responder when `nil`, to perform the
    /// action (`MenuAction`); `false`, logged, when no text view has focus.
    @MainActor @discardableResult
    func perform(to target: AnyObject? = nil) -> Bool {
        MenuAction.send(#selector(NSResponder.performTextFinderAction(_:)), tag: action.rawValue, to: target, title: title)
    }
}
