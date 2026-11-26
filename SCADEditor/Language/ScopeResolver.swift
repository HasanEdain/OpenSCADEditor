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

    let source: SourceText
    private(set) var bindings: [Binding] = []
    private(set) var uses: [NameUse] = []
    private(set) var assignmentGroups: [SourceRange: [SourceRange]] = [:]
    /// Each user-defined function's and module's parameters, by name, so a
    /// named argument resolves to the parameter it sets.
    var parameters: [SourceRange: [String: SourceRange]] = [:]

    init(source: SourceText) {
        self.source = source
    }

    mutating func resolveFile(_ root: SyntaxNode) {
        resolveStatements(Self.statements(in: root.nodes), in: ScopeFrame(parent: nil))
    }

    // MARK: Recording

    func text(_ token: Token) -> String { source.string(in: token.range) }

    mutating func bind(_ token: Token, _ namespace: Namespace, _ kind: Binding.Kind) {
        bindings.append(Binding(name: text(token), namespace: namespace, kind: kind, nameRange: token.range))
    }

    mutating func use(_ token: Token, _ namespace: Namespace, _ resolution: NameUse.Resolution) {
        uses.append(NameUse(name: text(token), namespace: namespace, range: token.range, resolution: resolution))
    }

    /// Adds an assignment to `frame`: the latest assignment wins, the first
    /// keeps its position.
    mutating func assign(_ token: Token, at index: Int, in frame: ScopeFrame) {
        bind(token, .variable, .assignment)
        let name = text(token)
        if let existing = frame.variables[name] {
            var group = assignmentGroups.removeValue(forKey: existing.binding) ?? [existing.binding]
            group.append(token.range)
            assignmentGroups[token.range] = group
            frame.variables[name] = ScopeFrame.Variable(binding: token.range, firstIndex: existing.firstIndex)
        } else {
            assignmentGroups[token.range] = [token.range]
            frame.variables[name] = ScopeFrame.Variable(binding: token.range, firstIndex: index)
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

    func lookupFunction(_ name: String, from frame: ScopeFrame) -> SourceRange? {
        var current: ScopeFrame? = frame
        while let scope = current {
            if let found = scope.functions[name] { return found }
            current = scope.parent
        }
        return nil
    }

    func lookupModule(_ name: String, from frame: ScopeFrame) -> SourceRange? {
        var current: ScopeFrame? = frame
        while let scope = current {
            if let found = scope.modules[name] { return found }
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
