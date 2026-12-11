import Foundation

/// Runs a file's values as OpenSCAD 2026.10.31 does: each scope's
/// functions defined, its assignments evaluated in the order of each name's
/// first assignment to its last assignment's value, then its statements.
/// Names are found through scope resolution, so evaluation and every other
/// feature read the language the same way.
///
/// Statements run without geometry (`Evaluator+Statements`). One
/// evaluation, one evaluator.
nonisolated final class Evaluator {

    /// The deepest nesting of calls before "Recursion detected". OpenSCAD
    /// stops by stack size, so its depth varies; a simple recursive function
    /// stops between 9,000 and 10,000 calls there.
    static let maximumCallDepth = 9_000
    /// OpenSCAD's limit on one call's tail calls of itself, the first call
    /// included: a million run, one more is "Recursion detected".
    static let maximumTailCalls = 1_000_000
    /// OpenSCAD's limit on a C-style `for`'s iterations.
    static let maximumLoopCount = 1_000_000

    /// The file whose code is running, and the files included around it
    /// (`inSource`).
    var source: SourceText
    var includes: [SourceFileID] = []
    let preview: Bool
    let root = EvaluationFrame(parent: nil)
    private let tree: SyntaxTree
    /// Every file's tree, the files `include`s lead to, and the used file
    /// defining each used function and module, from scope resolution.
    let trees: [SourceFileID: SyntaxTree]
    let includeTargets: [FileRange: SourceFileID]
    let usedDefinitions: [FileRange: SourceFileID]
    /// Each used file's top-level frame, made when one of its functions or
    /// modules is first looked up.
    var usedFrames: [SourceFileID: EvaluationFrame] = [:]
    private let uses: [FileRange: NameUse]
    /// The uses OpenSCAD warns are unknown each time they run, with the
    /// warning (`ScopeResolution.runtimeUnknowns`).
    private let unknowns: [FileRange: [String]]
    /// The experimental features followed, and what reads imported files
    /// (`ScopeResolution.features`, `.loader`).
    let features: Set<String>
    let loader: (any SourceLoader)?
    /// For each name's first assignment in a scope, its last, whose value wins.
    private let winners: [FileRange: FileRange]
    var callDepth = 0
    /// The names of the user-defined modules running, outermost first, for
    /// `parent_module()`.
    var moduleStack: [String] = []
    private(set) var warnings: [Diagnostic] = []
    /// What each `echo` printed, in the order OpenSCAD prints it.
    private(set) var echoes: [Echo] = []
    /// The files `import()` needed a grant to read (`Evaluator+Import`).
    var unreadImports: [UnreadImport] = []

    init(_ tree: SyntaxTree, resolution: ScopeResolution, preview: Bool) {
        self.tree = tree
        source = tree.source
        self.preview = preview
        trees = resolution.trees
        includeTargets = resolution.includeTargets
        usedDefinitions = resolution.usedDefinitions
        uses = Dictionary(resolution.uses.map { ($0.location, $0) }, uniquingKeysWith: { first, _ in first })
        unknowns = resolution.runtimeUnknowns()
        features = resolution.features
        loader = resolution.loader
        var winners: [FileRange: FileRange] = [:]
        for (winner, group) in resolution.assignmentGroups {
            if let first = group.first { winners[first] = winner }
        }
        self.winners = winners
    }

    /// Runs the file; the error that stopped it, if one did.
    func run() -> EvaluationError? {
        do {
            try runScope(tree.root.nodes, in: root)
            return nil
        } catch let error as EvaluationError {
            return error
        } catch {
            return EvaluationError(message: "\(error)", range: tree.root.range)
        }
    }

    /// Defines a scope's functions and modules, then evaluates its
    /// assignments, each in the file it was written in.
    func enter(_ statements: [ScopedStatement], in frame: EvaluationFrame) throws {
        var assignments: [FileRange: ScopedStatement] = [:]
        for statement in statements {
            inSource(statement) {
                let tokens = statement.node.significantTokens
                switch statement.node.kind {
                case .functionDefinition:
                    guard let name = tokens[safe: 1], name.kind == .identifier else { return }
                    frame.define(FunctionValue(node: statement.node, frame: frame, source: source), for: at(name))
                case .moduleDefinition:
                    guard let name = tokens[safe: 1], name.kind == .identifier else { return }
                    let module = ModuleValue(node: statement.node, frame: frame, source: source, includes: includes)
                    frame.define(module, for: at(name))
                case .assignment:
                    if let name = tokens.first { assignments[at(name)] = statement }
                default:
                    break
                }
            }
        }
        for statement in statements where statement.node.kind == .assignment {
            guard let first = inSource(statement, { statement.node.significantTokens.first.map(at) }),
                  let winner = winners[first], let assignment = assignments[winner] else { continue }
            try inSource(assignment) {
                guard let name = assignment.node.significantTokens.first else { return }
                let value = try assignment.node.nodes.first.map { try evaluate($0, in: frame) } ?? .undef
                frame.set(value, for: winner, name: text(name))
            }
        }
    }

    /// An `assert` statement or expression's check.
    func checkAssert(_ node: SyntaxNode, in frame: EvaluationFrame) throws {
        let arguments = node.nodes.first { $0.kind == .argumentList }?.nodes.filter { $0.kind == .argument } ?? []
        let condition = argument(arguments, position: 0, name: "condition")
        let conditionValue = try condition.flatMap(\.nodes.first).map { try evaluate($0, in: frame) } ?? .undef
        guard !conditionValue.isTruthy else { return }
        let message = try argument(arguments, position: 1, name: "message")?.nodes.first
            .map { try evaluate($0, in: frame).echoed }
        let printed = condition?.nodes.first.map(ExpressionPrinter(source: source).string) ?? ""
        let keyword = node.significantTokens.first?.range ?? node.range
        throw EvaluationError(message: EvaluationError.assertionFailed(printed, message: message), range: keyword)
    }

    /// The argument at `position` among the unnamed ones, or named `name`.
    private func argument(_ arguments: [SyntaxNode], position: Int, name: String) -> SyntaxNode? {
        if let named = arguments.first(where: { ScopeResolver.argumentName($0).map(text) == name }) { return named }
        return arguments.filter { ScopeResolver.argumentName($0) == nil }[safe: position]
    }

    // MARK: Names

    func text(_ token: Token) -> String { source.string(in: token.range) }

    /// `token`'s place in this file: the identity its binding or use has.
    func at(_ token: Token) -> FileRange { FileRange(file: source.file, range: token.range) }

    func use(at token: Token) -> NameUse? { uses[at(token)] }

    /// A variable's value: its binding's, a built-in constant's, a `$`
    /// variable's from its callers or OpenSCAD's default, or `undef`, warned
    /// of as OpenSCAD warns, each time it is read.
    func variable(_ token: Token, in frame: EvaluationFrame) -> Value {
        guard let use = uses[at(token)] else { return .undef }
        if case .binding(let range) = use.resolution { return frame.value(for: range) ?? .undef }
        if let constant = BuiltinNames.constants[use.name] { return constant }
        if let value = specialValue(use.name, in: frame) { return value }
        warnIfUnknown(token)
        return .undef
    }

    func special(_ name: String, in frame: EvaluationFrame) -> Value {
        specialValue(name, in: frame) ?? .undef
    }

    /// A `$` variable's value from its callers, or OpenSCAD's own; `nil` when nothing sets it.
    private func specialValue(_ name: String, in frame: EvaluationFrame) -> Value? {
        guard name.hasPrefix("$") else { return nil }
        if let value = frame.special(name) { return value }
        if name == BuiltinNames.previewVariable { return .bool(preview) }
        return BuiltinNames.specialDefaults[name]
    }

    /// Warns that the name at `token` is unknown, as OpenSCAD does each
    /// time it runs it; `false`, saying nothing, if it isn't one it warns of.
    @discardableResult
    func warnIfUnknown(_ token: Token) -> Bool {
        guard let messages = unknowns[at(token)] else { return false }
        for message in messages { warn(message, at: token.range) }
        return true
    }

    /// Records a warning; the warnings leaf decides which OpenSCAD gives.
    func warn(_ message: String, at range: SourceRange) {
        guard let line = source.position(of: range.start)?.line else { return }
        warnings.append(Diagnostic(message: message, file: source.file, range: range, line: line, severity: .warning))
    }

    /// Prints an `echo` statement's or expression's arguments as OpenSCAD
    /// does: each value as it echoes, a named one as `name = value`, joined
    /// by commas, marked at the `echo` keyword.
    func echo(_ node: SyntaxNode, in frame: EvaluationFrame) throws {
        let list = node.nodes.first { $0.kind == .argumentList }
        var parts: [String] = []
        for argument in list?.nodes ?? [] where argument.kind == .argument {
            let value = try argument.nodes.first.map { try evaluate($0, in: frame) } ?? .undef
            parts.append(ScopeResolver.argumentName(argument).map { "\(text($0)) = \(value.echoed)" } ?? value.echoed)
        }
        let range = node.significantTokens.first?.range ?? node.range
        guard let line = source.position(of: range.start)?.line else { return }
        echoes.append(Echo(text: parts.joined(separator: ", "), file: source.file, range: range, line: line))
    }
}
