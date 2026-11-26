import Foundation

/// OpenSCAD's operators and punctuation. Two-character symbols are listed
/// first so the lexer tries them before their one-character prefixes.
nonisolated enum Symbol: String, CaseIterable, Sendable {
    case lessOrEqual = "<=", greaterOrEqual = ">=", equal = "==", notEqual = "!="
    case and = "&&", or = "||", shiftLeft = "<<", shiftRight = ">>"
    case bitAnd = "&", bitOr = "|", bitNot = "~"
    case openParen = "(", closeParen = ")", openBracket = "[", closeBracket = "]"
    case openBrace = "{", closeBrace = "}", semicolon = ";", comma = ",", dot = "."
    case assign = "=", question = "?", colon = ":"
    case plus = "+", minus = "-", star = "*", slash = "/", percent = "%", caret = "^"
    case bang = "!", less = "<", greater = ">", hash = "#"
}
