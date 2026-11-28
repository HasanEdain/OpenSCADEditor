import Foundation

/// A color the editor's theme sets and Settings lets the user change: each
/// syntax style's text color, and the bracket pair's background. Its raw
/// value is what the saved overrides store, so a case is never renamed.
nonisolated enum ColorSlot: String, CaseIterable, Codable, Sendable {
    case comment
    case string
    case number
    case keyword
    case specialVariable
    case module
    case function
    case builtin
    case error
    case bracketPair

    init(_ style: HighlightStyle) {
        switch style {
        case .comment: self = .comment
        case .string: self = .string
        case .number: self = .number
        case .keyword: self = .keyword
        case .specialVariable: self = .specialVariable
        case .module: self = .module
        case .function: self = .function
        case .builtin: self = .builtin
        case .error: self = .error
        }
    }

    /// The asset catalog's name for the slot's standard color, with its
    /// light and dark values.
    var assetName: String {
        switch self {
        case .comment: "Syntax/Comment"
        case .string: "Syntax/String"
        case .number: "Syntax/Number"
        case .keyword: "Syntax/Keyword"
        case .specialVariable: "Syntax/SpecialVariable"
        case .module: "Syntax/Module"
        case .function: "Syntax/Function"
        case .builtin: "Syntax/Builtin"
        case .error: "Syntax/Error"
        case .bracketPair: "Syntax/BracketPair"
        }
    }

    /// The name Settings shows.
    var title: String {
        switch self {
        case .comment: "Comments"
        case .string: "Strings"
        case .number: "Numbers"
        case .keyword: "Keywords"
        case .specialVariable: "Special variables ($fn)"
        case .module: "Your modules"
        case .function: "Your functions"
        case .builtin: "Built-ins"
        case .error: "Errors"
        case .bracketPair: "Bracket pair (background)"
        }
    }

    /// Whether the slot colors a background, under plain text, rather than
    /// text over the editor's background.
    var isBackground: Bool { self == .bracketPair }
}
