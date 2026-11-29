import Foundation

/// A variable defined in an inner scope with the name of one visible just
/// outside it, which it hides there: a parameter, an inner assignment, or a
/// `let` or loop variable. OpenSCAD gives no message for it.
nonisolated struct Shadow: Hashable, Sendable {
    /// The inner binding, which hides `outer`.
    let inner: Binding
    /// What the name means just outside the inner binding's scope.
    let outer: FileRange
    /// Whether the inner binding's own value reads the name it hides, as in
    /// `let(x = x + 1)`: the new value is made from the old on purpose.
    let readsOuter: Bool
}
