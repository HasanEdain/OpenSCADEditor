import Foundation

/// Why Surround With… can't wrap what the caret or selection points at, said in its popover.
nonisolated enum SurroundRefusal: Error, Equatable, Sendable {
    /// The selection isn't a run of whole sibling statements.
    case notWhole
    /// No `(`, `[` or `{` follows the caret.
    case noOpener
    /// The first opener after the caret has no partner.
    case unbalanced
    /// The opener's statement isn't finished.
    case notClosed
    /// It assigns or defines a name, which the call's block would hide from the code after it.
    case definesName
    /// Wrapping would change how the call holding it treats its children.
    case grouping(ChildGrouping.Refusal)

    var message: String {
        switch self {
        case .notWhole: "Select whole statements, or put the caret before one"
        case .noOpener: "No `(`, `[` or `{` follows the caret"
        case .unbalanced: "The first bracket after the caret isn't closed"
        case .notClosed: "The statement isn't finished"
        case .definesName: "It assigns or defines a name, which the call's block would hide from the code after it"
        case .grouping(let refusal): refusal.message
        }
    }
}
