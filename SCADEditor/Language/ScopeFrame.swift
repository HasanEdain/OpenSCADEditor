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
        /// Where it is seen from, when that isn't its whole scope: a `let`
        /// or loop variable is seen after its own argument (`VisibleScopes`).
        var visibleFrom: SourceOffset?
    }

    let parent: ScopeFrame?
    /// A module's or function's own scope, or the children of a module
    /// call, which run inside the module: a `$` name is not looked for past
    /// it, since beyond it the value comes from the call.
    let isCallScope: Bool
    /// The file and the text this scope governs, for `VisibleScopes`;
    /// `nil` for a scope no text is resolved in directly.
    let file: SourceFileID
    let range: SourceRange?
    /// A function literal's body, resolved with no assignment's order rule
    /// (`ScopeResolver.Cutoff`) around it, and, in a `let`, once every
    /// binding is made, so it sees its whole `let`.
    var clearsCutoff = false
    var seesWholeParent = false

    var variables: [String: Variable] = [:]
    var functions: [String: FileRange] = [:]
    var modules: [String: FileRange] = [:]
    /// Functions and modules from `use`d files, a later `use` winning; found
    /// only after the scope's own (a file's own definitions win).
    var usedFunctions: [String: FileRange] = [:]
    var usedModules: [String: FileRange] = [:]

    init(parent: ScopeFrame?, isCallScope: Bool = false, file: SourceFileID, range: SourceRange?) {
        self.parent = parent
        self.isCallScope = isCallScope
        self.file = file
        self.range = range
    }
}
