import Foundation

/// List comprehensions: the elements a vector element stands for.
nonisolated extension Evaluator {

    /// An element's values: one for an expression, any number for a generator.
    func elements(_ node: SyntaxNode, in frame: EvaluationFrame) throws -> [Value] {
        let parts = node.nodes
        switch node.kind {
        case .comprehensionFor:
            guard let body = parts.last else { return [] }
            let bindings = parts.dropLast().filter { $0.kind == .argument }
            return try loop(bindings[...], body: body, in: frame)
        case .comprehensionCFor:
            return try cStyleFor(node, in: frame)
        case .comprehensionIf:
            guard let condition = parts.first else { return [] }
            let branch = try evaluate(condition, in: frame).isTruthy ? parts[safe: 1] : parts[safe: 2]
            return try branch.map { try elements($0, in: frame) } ?? []
        case .comprehensionEach:
            guard let operand = parts.first else { return [] }
            return try elements(operand, in: frame).flatMap { eachIterated($0, at: node) }
        case .comprehensionLet:
            let (body, inner) = try prelude(node, in: frame)
            return try body.map { try elements($0, in: inner) } ?? []
        case .parenthesized where parts.first.map(Self.isGenerator) ?? false:
            return try parts.first.map { try elements($0, in: frame) } ?? []
        default:
            return [try evaluate(node, in: frame)]
        }
    }

    private static func isGenerator(_ node: SyntaxNode) -> Bool {
        switch node.kind {
        case .comprehensionFor, .comprehensionCFor, .comprehensionIf, .comprehensionEach, .comprehensionLet: true
        case .parenthesized: node.nodes.first.map(isGenerator) ?? false
        default: false
        }
    }

    /// `for (a = …, b = …)`: the first binding outermost, each later one
    /// seeing those before it. A range with too many values gives nothing.
    private func loop(_ bindings: ArraySlice<SyntaxNode>, body: SyntaxNode, in frame: EvaluationFrame) throws -> [Value] {
        guard let binding = bindings.first else { return try elements(body, in: frame) }
        let source = try binding.nodes.first.map { try evaluate($0, in: frame) } ?? .undef
        let name = ScopeResolver.argumentName(binding)
        var result: [Value] = []
        for item in iterated(source, at: binding) {
            let inner = EvaluationFrame(parent: frame)
            if let name { inner.set(item, for: at(name), name: text(name)) }
            result += try loop(bindings.dropFirst(), body: body, in: inner)
        }
        return result
    }

    /// `for (init; condition; update)`: the update's assignments in order,
    /// each seeing those before it, for at most `maximumLoopCount` turns.
    private func cStyleFor(_ node: SyntaxNode, in frame: EvaluationFrame) throws -> [Value] {
        var sections: [[SyntaxNode]] = [[]]
        for child in node.children {
            switch child {
            case .token(let token) where token.kind == .symbol(.semicolon): sections.append([])
            case .node(let part): sections[sections.count - 1].append(part)
            default: break
            }
        }
        guard sections.count == 3, let body = sections[2].last, let condition = sections[1].first else { return [] }
        let updates = sections[2].dropLast()
        var current = EvaluationFrame(parent: frame)
        try bindSequentially(sections[0], in: current)
        var result: [Value] = []
        var count = 0
        while try evaluate(condition, in: current).isTruthy {
            count += 1
            guard count <= Self.maximumLoopCount else {
                throw EvaluationError(message: EvaluationError.loopLimit, range: node.significantTokens.first?.range ?? node.range)
            }
            result += try elements(body, in: current)
            let next = EvaluationFrame(parent: frame)
            for binding in sections[0] {
                guard let name = ScopeResolver.argumentName(binding) else { continue }
                next.set(current.value(for: at(name)) ?? .undef, for: at(name), name: text(name))
            }
            for update in updates {
                guard let name = ScopeResolver.argumentName(update) else { continue }
                // A loop variable's reassignment is a use of it; any other
                // name is a variable of its own, which later updates read.
                var target = at(name)
                if let use = use(at: name), case .binding(let range) = use.resolution { target = range }
                let value = try update.nodes.first.map { try evaluate($0, in: next) } ?? .undef
                next.set(value, for: target, name: text(name))
            }
            current = next
        }
        return result
    }
}
