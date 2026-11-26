import Foundation

/// The words OpenSCAD 2026.10.31 reserves: none can be a variable's name.
/// (`intersection_for` is not one; it is an ordinary name.)
nonisolated enum Keyword: String, CaseIterable, Sendable {
    case module, function, `if`, `else`, `for`, `let`, assert, echo, each
    case `true`, `false`, undef, use, include
}
