import AppKit
import SwiftUI

/// A command of the View menu's folding group: its title, its key, and the
/// fold it asks of the focused editor (`SourceNSTextView.performFoldCommand(_:)`).
enum FoldCommand: Int, CaseIterable {
    case fold
    case unfold
    case foldAll
    case unfoldAll

    var title: String {
        switch self {
        case .fold: "Fold"
        case .unfold: "Unfold"
        case .foldAll: "Fold All"
        case .unfoldAll: "Unfold All"
        }
    }

    var key: KeyEquivalent {
        switch self {
        case .fold, .foldAll: .leftArrow
        case .unfold, .unfoldAll: .rightArrow
        }
    }

    var modifiers: EventModifiers {
        switch self {
        case .fold, .unfold: [.command, .option]
        case .foldAll, .unfoldAll: [.command, .option, .shift]
        }
    }

    /// Asks `target`, or the focused editor when `nil`, to fold; `false`,
    /// logged, when no editor has focus.
    @MainActor @discardableResult
    func perform(to target: AnyObject? = nil) -> Bool {
        MenuAction.send(#selector(SourceNSTextView.performFoldCommand(_:)), tag: rawValue, to: target, title: title)
    }
}
