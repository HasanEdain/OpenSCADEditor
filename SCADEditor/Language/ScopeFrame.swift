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
    /// A module's or function's own scope, or the children of a module
    /// call, which run inside the module: a `$` name is not looked for past
    /// it, since beyond it the value comes from the call.
    let isCallScope: Bool

    var variables: [String: Variable] = [:]
    var functions: [String: SourceRange] = [:]
    var modules: [String: SourceRange] = [:]

    init(parent: ScopeFrame?, isCallScope: Bool = false) {
        self.parent = parent
        self.isCallScope = isCallScope
    }
}
