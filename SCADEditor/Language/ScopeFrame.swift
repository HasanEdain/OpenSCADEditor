import Foundation

/// One scope while names are being resolved: the definitions it holds, in
/// each namespace, and the scope around it. Used only inside the resolver.
nonisolated final class ScopeFrame {

    /// A variable's binding in this scope: its last assignment (the one that
    /// wins for the whole scope), and the position of its first, which the
    /// order rule compares against.
    struct Variable {
        var binding: FileRange
        let firstIndex: Int
    }

    let parent: ScopeFrame?
    /// A module's or function's own scope, or the children of a module
    /// call, which run inside the module: a `$` name is not looked for past
    /// it, since beyond it the value comes from the call.
    let isCallScope: Bool

    var variables: [String: Variable] = [:]
    var functions: [String: FileRange] = [:]
    var modules: [String: FileRange] = [:]
    /// Functions and modules from `use`d files, a later `use` winning; found
    /// only after the scope's own (a file's own definitions win).
    var usedFunctions: [String: FileRange] = [:]
    var usedModules: [String: FileRange] = [:]

    init(parent: ScopeFrame?, isCallScope: Bool = false) {
        self.parent = parent
        self.isCallScope = isCallScope
    }
}
