import Foundation

/// Statements, run as OpenSCAD 2026.10.31 runs them, without geometry: what
/// they do here is evaluate, check asserts and call modules.
nonisolated extension Evaluator {

    /// A scope: its definitions and assignments, then each statement in
    /// order, bare blocks opened up and included files spliced in.
    func runScope(_ nodes: [SyntaxNode], in frame: EvaluationFrame) throws {
        let statements = expanded(nodes)
        try enter(statements, in: frame)
        for statement in statements {
            try inSource(statement) { try run(statement.node, in: frame) }
        }
    }

    func run(_ statement: SyntaxNode, in frame: EvaluationFrame) throws {
        let parts = statement.nodes
        switch statement.kind {
        case .moduleCall:
            try instantiate(statement, in: frame)
        case .forStatement:
            let bindings = parts.first { $0.kind == .argumentList }?.nodes.filter { $0.kind == .argument } ?? []
            try loop(bindings[...], child: child(of: statement), in: frame)
        case .letStatement:
            let inner = EvaluationFrame(parent: frame)
            try bindSequentially(parts.first { $0.kind == .argumentList }?.nodes ?? [], in: inner)
            try runChild(child(of: statement), in: inner)
        case .ifStatement:
            guard let condition = parts.first else { return }
            if try evaluate(condition, in: frame).isTruthy {
                try runChild(parts.dropFirst().first { $0.kind != .elseClause }, in: frame)
            } else if let otherwise = parts.first(where: { $0.kind == .elseClause }) {
                try runChild(otherwise.nodes.first, in: frame)
            }
        case .assertStatement:
            try checkAssert(statement, in: frame)
            try runChild(child(of: statement), in: frame)
        case .echoStatement:
            _ = try arguments(parts.first { $0.kind == .argumentList }, in: frame)
            try runChild(child(of: statement), in: frame)
        case .modifier:
            guard !ModuleInvocation.isDisabled(statement), let inner = parts.first else { return }
            try run(inner, in: frame)
        case .block:
            try runChild(statement, in: frame)
        default:
            break
        }
    }

    /// What follows a call, `for`, `if`, `let`, `assert` or `echo`: a block
    /// is a new scope; an `include` is spliced in where it is; a single
    /// statement runs where it is.
    func runChild(_ child: SyntaxNode?, in frame: EvaluationFrame) throws {
        guard let child else { return }
        if child.kind == .block {
            try runScope(child.nodes, in: EvaluationFrame(parent: frame))
        } else if child.kind == .includeStatement {
            try runScope([child], in: frame)
        } else {
            try run(child, in: frame)
        }
    }

    /// A statement's child: the statement after its arguments, if any.
    func child(of statement: SyntaxNode) -> SyntaxNode? {
        guard let last = statement.nodes.last, last.kind != .argumentList else { return nil }
        return last
    }

    /// `for (a = …, b = …) child`: the first binding outermost, each later one
    /// seeing those before it. A range with too many values runs nothing.
    func loop(_ bindings: ArraySlice<SyntaxNode>, child: SyntaxNode?, in frame: EvaluationFrame) throws {
        guard let binding = bindings.first else {
            try runChild(child, in: frame)
            return
        }
        let source = try binding.nodes.first.map { try evaluate($0, in: frame) } ?? .undef
        let name = ScopeResolver.argumentName(binding)
        for item in iterated(source, at: binding) {
            let inner = EvaluationFrame(parent: frame)
            if let name { inner.set(item, for: at(name), name: text(name)) }
            try loop(bindings.dropFirst(), child: child, in: inner)
        }
    }
}
