import Foundation

/// Why a variable can't be inlined, said in the inline popover.
nonisolated enum InlineRefusal: Error, Equatable, Sendable {
    /// No variable's assignment or use is there.
    case notAVariable
    /// A parameter, loop or `let` variable: there is no one value to put in its place.
    case notAnAssignment(String)
    /// A `$` variable, which callers set.
    case dollarVariable(String)
    /// Assigned more than once in its scope, on these lines: its uses don't all mean one assignment.
    case reassigned(name: String, lines: [Int])
    /// Used from another file, which inlining here can't change.
    case usedElsewhere(file: String)
    /// Its value prints or checks (`echo`, `assert`): once per use, or never.
    case hasSideEffects(String)
    /// After inlining, a name in the value, or another use, would mean something else.
    case changesMeaning(name: String, line: Int)

    var message: String {
        switch self {
        case .notAVariable: "Put the caret on a variable's assignment or one of its uses"
        case .notAnAssignment(let name): "`\(name)` is a parameter or loop variable; it has no one value to inline"
        case .dollarVariable(let name): "`\(name)` is set by whoever calls; its value isn't known here"
        case .reassigned(let name, let lines):
            "`\(name)` is assigned more than once, on lines " + lines.dropLast().map(String.init).joined(separator: ", ")
                + " and \(lines.last ?? 0)"
        case .usedElsewhere(let file): "It is used in \(file); inlining across files comes later"
        case .hasSideEffects(let name): "`\(name)`'s value echoes or asserts, which would happen once per use"
        case .changesMeaning(let name, let line): "`\(name)` on line \(line) would mean something else"
        }
    }
}
