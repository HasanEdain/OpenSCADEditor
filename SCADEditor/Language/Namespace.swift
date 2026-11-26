import Foundation

/// OpenSCAD's three separate namespaces: a variable, a function and a module
/// may share a name without clashing.
nonisolated enum Namespace: Hashable, Sendable {
    case variable, function, module
}
