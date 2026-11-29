import Foundation

/// Resolves the names in a tree, scope by scope. Each statement list is
/// handled in two passes: `declare` collects its definitions (so modules and
/// functions are hoisted, and a variable's binding is its last assignment),
/// then the statements are resolved in order, which the order rule needs.
nonisolated struct ScopeResolver {

    /// Where an assignment's right-hand side is evaluated: a use there sees a
    /// variable of `frame` only if that variable's first assignment comes
    /// before position `index`. Other uses see their whole scope.
    struct Cutoff {
        let frame: ScopeFrame
        let index: Int
    }

    /// The file whose statements are being resolved: the document, or a
    /// file it uses or includes.
    var source: SourceText
    /// The files being included around the statements being resolved,
    /// outermost first; the document, or a used file, isn't one of them.
    var includes: [SourceFileID] = []
    let loader: (any SourceLoader)?
    let cache: UsedFileCache?

    var bindings: [Binding] = []
    var uses: [NameUse] = []
    var assignmentGroups: [FileRange: [FileRange]] = [:]
    /// Each user-defined function's and module's parameters, by name, so a
    /// named argument resolves to the parameter it sets.
    var parameters: [FileRange: [String: FileRange]] = [:]
    /// While a `let`'s bindings are resolved, the bodies of the function
    /// literals in them, resolved once every binding is made: a literal
    /// runs when called, so it sees all of its `let`, itself included.
    var deferredBodies: [(body: SyntaxNode, scope: ScopeFrame)]?
    var references: [FileReference] = []
    /// The file each `include` leads to, by its `<…>` token, spliced or refused.
    var includeTargets: [FileRange: SourceFileID] = [:]
    /// Each used file's own top-level functions and modules, by binding,
    /// and the used file whose top-level scope defines them.
    var usedDefinitions: [FileRange: SourceFileID] = [:]
    /// Every file's tree: the document's, and each one read.
    var trees: [SourceFileID: SyntaxTree] = [:]
    /// What each `<name>` from each file loaded as, so a file is read once.
    var loads: [LoadKey: Loaded] = [:]
    /// Every load made, and what it gave: what this resolution depends on.
    var loadOutcomes: [LoadKey: LoadOutcome] = [:]
    /// Each used file's resolution, once adopted.
    var usedFiles: [SourceFileID: UsedFileResolution] = [:]
    /// Used files being resolved, the document first: using one of them
    /// again adds nothing.
    var resolving: Set<SourceFileID> = []
    /// False once a `use` cycle cut the resolution short: what it found then
    /// depends on where it started, so it isn't cached.
    var isComplete = true
    /// Every scope made, in order, and each assignment's value with the
    /// order rule it is resolved under: what `VisibleScopes` is built from.
    var frames: [ScopeFrame] = []
    var cutoffs: [(file: SourceFileID, range: SourceRange, cutoff: Cutoff)] = []

    init(source: SourceText, loader: (any SourceLoader)?, cache: UsedFileCache?) {
        self.source = source
        self.loader = loader
        self.cache = cache
    }

    /// Resolves a whole file in a new top-level scope, which it returns.
    @discardableResult
    mutating func resolveFile(_ tree: SyntaxTree) -> ScopeFrame {
        trees[tree.source.file] = tree
        resolving.insert(tree.source.file)
        let whole = SourceRange(start: SourceOffset(utf8: 0), end: tree.source.end) ?? SourceRange(emptyAt: tree.source.end)
        let root = newScope(parent: nil, covering: whole)
        resolveStatements(tree.root.nodes, in: root)
        return root
    }

    /// A new scope, governing `range` of the file being resolved.
    mutating func newScope(parent: ScopeFrame?, isCallScope: Bool = false, covering range: SourceRange?) -> ScopeFrame {
        let frame = ScopeFrame(parent: parent, isCallScope: isCallScope, file: source.file, range: range)
        frames.append(frame)
        return frame
    }

    // MARK: Recording

    func text(_ token: Token) -> String { source.string(in: token.range) }

    /// `token`'s place in this file: a binding's or use's identity.
    func at(_ token: Token) -> FileRange { FileRange(file: source.file, range: token.range) }

    mutating func bind(_ token: Token, _ namespace: Namespace, _ kind: Binding.Kind) {
        bindings.append(Binding(name: text(token), namespace: namespace, kind: kind, location: at(token)))
    }

    mutating func use(_ token: Token, _ namespace: Namespace, _ resolution: NameUse.Resolution) {
        uses.append(NameUse(name: text(token), namespace: namespace, location: at(token), resolution: resolution))
    }

    /// Adds an assignment to `frame`: the latest assignment wins, the first
    /// keeps its position.
    mutating func assign(_ token: Token, at index: Int, in frame: ScopeFrame) {
        bind(token, .variable, .assignment)
        let name = text(token)
        if let existing = frame.variables[name] {
            var group = assignmentGroups.removeValue(forKey: existing.binding) ?? [existing.binding]
            group.append(at(token))
            assignmentGroups[at(token)] = group
            frame.variables[name] = ScopeFrame.Variable(binding: at(token), firstIndex: existing.firstIndex)
        } else {
            assignmentGroups[at(token)] = [at(token)]
            frame.variables[name] = ScopeFrame.Variable(binding: at(token), firstIndex: index)
        }
    }

    // MARK: Lookup

    /// A variable use. A `$` name is looked for only up to the nearest module
    /// or function scope, or a module call's children; past it, its callers
    /// set it.
    func lookupVariable(_ name: String, from frame: ScopeFrame, cutoff: Cutoff?) -> NameUse.Resolution {
        let isSpecial = name.hasPrefix("$")
        var current: ScopeFrame? = frame
        while let scope = current {
            if let variable = scope.variables[name],
               !(cutoff.map { $0.frame === scope && variable.firstIndex >= $0.index } ?? false) {
                return .binding(variable.binding)
            }
            if isSpecial, scope.isCallScope { return .dynamic }
            current = scope.parent
        }
        return .unresolved
    }

    func lookupFunction(_ name: String, from frame: ScopeFrame) -> FileRange? {
        var current: ScopeFrame? = frame
        while let scope = current {
            if let found = scope.functions[name] ?? scope.usedFunctions[name] { return found }
            current = scope.parent
        }
        return nil
    }

    func lookupModule(_ name: String, from frame: ScopeFrame) -> FileRange? {
        var current: ScopeFrame? = frame
        while let scope = current {
            if let found = scope.modules[name] ?? scope.usedModules[name] { return found }
            current = scope.parent
        }
        return nil
    }

    // MARK: Tree helpers

    /// A statement list with bare `{ }` blocks opened up: they make no scope,
    /// so their statements belong to the list around them.
    static func statements(in nodes: [SyntaxNode]) -> [SyntaxNode] {
        nodes.flatMap { $0.kind == .block ? statements(in: $0.nodes) : [$0] }
    }

    /// The name of a named argument (`name = value`), if it is one.
    static func argumentName(_ argument: SyntaxNode) -> Token? {
        let tokens = argument.significantTokens
        guard tokens.count >= 2, tokens[0].kind == .identifier || tokens[0].kind == .specialVariable,
              tokens[1].kind == .symbol(.assign) else { return nil }
        return tokens[0]
    }
}
