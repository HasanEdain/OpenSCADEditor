import AppKit
import os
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

    private static let logger = Logger(subsystem: "com.npcdevelopment.scadeditor", category: "editor")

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
    /// action, as a menu item tagged with it would; `false`, logged, when
    /// nothing takes it (no text view has focus). Who takes it is found
    /// first: sent to an explicit target that can't take it, `sendAction`
    /// raises rather than returning `false`.
    @MainActor @discardableResult
    func perform(to target: AnyObject? = nil) -> Bool {
        let selector = #selector(NSResponder.performTextFinderAction(_:))
        let sender = NSMenuItem()
        sender.tag = action.rawValue
        let receiver: Any? = if let target {
            target.responds(to: selector) ? target : nil
        } else {
            NSApp.target(forAction: selector, to: nil, from: sender)
        }
        guard let receiver else {
            Self.logger.notice("\(title, privacy: .public) found nothing to search: no text view has focus")
            return false
        }
        return NSApp.sendAction(selector, to: receiver, from: sender)
    }
}
