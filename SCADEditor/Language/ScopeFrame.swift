import Foundation

/// One scope while names are being resolved: the definitions it holds, in
/// each namespace, and the scope around it. Used only inside the resolver.
nonisolated final class ScopeFrame {

    /// A variable's binding in this scope: its last assignment (the one that
    /// wins for the whole scope), and the position of its first, which the
    /// order rule compares against.
    struct Variable {
        var binding: SourceRange
        let firstIndex: Int
    }

    let parent: ScopeFrame?
    /// A module or function's own scope: a `$` name is not looked for past it,
    /// since beyond it the value comes from whoever called.
    let isDefinition: Bool

    var variables: [String: Variable] = [:]
    var functions: [String: SourceRange] = [:]
    var modules: [String: SourceRange] = [:]

    init(parent: ScopeFrame?, isDefinition: Bool = false) {
        self.parent = parent
        self.isDefinition = isDefinition
    }
}
