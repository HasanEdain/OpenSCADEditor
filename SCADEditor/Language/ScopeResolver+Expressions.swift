import Foundation

/// Expressions: names, calls, and the expressions that make scopes.
nonisolated extension ScopeResolver {

    mutating func resolveExpression(_ node: SyntaxNode, in frame: ScopeFrame, cutoff: Cutoff?) {
        switch node.kind {
        case .name:
            guard let token = node.significantTokens.first else { return }
            use(token, .variable, lookupVariable(text(token), from: frame, cutoff: cutoff))
        case .call:
            resolveCall(node, in: frame, cutoff: cutoff)
        case .member:
            if let object = node.nodes.first { resolveExpression(object, in: frame, cutoff: cutoff) }
        case .letExpression, .comprehensionLet:
            let inner = newScope(parent: frame, covering: node.range)
            if let arguments = node.nodes.first(where: { $0.kind == .argumentList }) {
                bindSequentially(arguments.nodes, in: inner, cutoff: cutoff, kind: .letVariable)
            }
            if let body = node.nodes.last, body.kind != .argumentList { resolveExpression(body, in: inner, cutoff: cutoff) }
        case .assertExpression, .echoExpression:
            if let arguments = node.nodes.first(where: { $0.kind == .argumentList }) {
                resolveArguments(arguments, in: frame, cutoff: cutoff, parameters: nil)
            }
            if let body = node.nodes.last, body.kind != .argumentList { resolveExpression(body, in: frame, cutoff: cutoff) }
        case .functionLiteral:
            resolveFunctionLiteral(node, in: frame, cutoff: cutoff)
        case .comprehensionFor:
            let inner = newScope(parent: frame, covering: node.range)
            bindSequentially(node.nodes.filter { $0.kind == .argument }, in: inner, cutoff: cutoff, kind: .loopVariable)
            if let element = node.nodes.last, element.kind != .argument { resolveExpression(element, in: inner, cutoff: cutoff) }
        case .comprehensionCFor:
            resolveCStyleFor(node, in: frame, cutoff: cutoff)
        default:
            for child in node.nodes { resolveExpression(child, in: frame, cutoff: cutoff) }
        }
    }

    /// `f(…)`: a function by that name first, a built-in one included, else
    /// a variable holding one.
    private mutating func resolveCall(_ node: SyntaxNode, in frame: ScopeFrame, cutoff: Cutoff?) {
        guard let callee = node.nodes.first else { return }
        var calleeParameters: [String: FileRange]?
        if callee.kind == .name, let token = callee.significantTokens.first {
            if let function = lookupFunction(text(token), from: frame) {
                use(token, .function, .binding(function))
                calleeParameters = parameters[function]
            } else if BuiltinNames.functions.contains(text(token)) {
                // A built-in function wins over a variable of the same name.
                use(token, .function, .unresolved)
            } else {
                // Neither a function nor a variable: OpenSCAD calls it an
                // unknown function, so the use is a function's.
                let variable = lookupVariable(text(token), from: frame, cutoff: cutoff)
                use(token, variable == .unresolved ? .function : .variable, variable)
            }
        } else {
            resolveExpression(callee, in: frame, cutoff: cutoff)
        }
        if let arguments = node.nodes.first(where: { $0.kind == .argumentList }) {
            resolveArguments(arguments, in: frame, cutoff: cutoff, parameters: calleeParameters)
        }
    }

    /// Arguments: each value, and a named argument's name as a use of the
    /// callee's parameter when the callee is defined in this file.
    mutating func resolveArguments(_ list: SyntaxNode, in frame: ScopeFrame, cutoff: Cutoff?,
                                   parameters: [String: FileRange]?) {
        for argument in list.nodes where argument.kind == .argument {
            if let name = Self.argumentName(argument), let parameter = parameters?[text(name)] {
                use(name, .variable, .binding(parameter))
            }
            if let value = argument.nodes.first { resolveExpression(value, in: frame, cutoff: cutoff) }
        }
    }

    /// `name = value, …` binding in order: each value sees the names bound
    /// before it, but not its own, so `let(i = i + 5)` reads the outer `i`.
    /// A function literal in a `let` sees the whole `let` (`deferredBodies`).
    mutating func bindSequentially(_ arguments: [SyntaxNode], in frame: ScopeFrame, cutoff: Cutoff?,
                                   kind: Binding.Kind) {
        let outer = deferredBodies
        if kind == .letVariable { deferredBodies = [] }
        for argument in arguments where argument.kind == .argument {
            if let value = argument.nodes.first { resolveExpression(value, in: frame, cutoff: cutoff) }
            guard let name = Self.argumentName(argument) else { continue }
            bind(name, .variable, kind)
            frame.variables[text(name)] = ScopeFrame.Variable(binding: at(name), firstIndex: -1,
                                                              visibleFrom: argument.range.end)
        }
        guard kind == .letVariable else { return }
        let bodies = deferredBodies ?? []
        deferredBodies = outer
        for (body, scope) in bodies { resolveExpression(body, in: scope, cutoff: nil) }
    }

    /// `function(params) body`: defaults where the literal is, the body later,
    /// when called, so it sees its whole scope.
    private mutating func resolveFunctionLiteral(_ node: SyntaxNode, in frame: ScopeFrame, cutoff: Cutoff?) {
        let literalBody = node.nodes.last.flatMap { $0.kind == .parameterList ? nil : $0 }
        let scope = newScope(parent: frame, isCallScope: true, covering: literalBody?.range)
        scope.clearsCutoff = true
        scope.seesWholeParent = deferredBodies != nil
        for parameter in node.nodes.first(where: { $0.kind == .parameterList })?.nodes ?? []
        where parameter.kind == .parameter {
            guard let name = parameter.significantTokens.first else { continue }
            if let value = parameter.nodes.first { resolveExpression(value, in: frame, cutoff: cutoff) }
            bind(name, .variable, .parameter)
            scope.variables[text(name)] = ScopeFrame.Variable(binding: at(name), firstIndex: -1)
        }
        guard let body = node.nodes.last, body.kind != .parameterList else { return }
        if deferredBodies != nil {
            deferredBodies?.append((body, scope))
        } else {
            resolveExpression(body, in: scope, cutoff: nil)
        }
    }

    /// `for (init; condition; update) element`: the init bindings are the
    /// loop's variables. The update assigns in order, each assignment seeing
    /// the ones before it: one to a loop variable reassigns it, one to any
    /// other name makes a variable the later assignments see (OpenSCAD
    /// 2026.10.31 runs `j = i, i = j + 1`). The condition and element don't
    /// see those: on the first pass they don't exist yet.
    private mutating func resolveCStyleFor(_ node: SyntaxNode, in frame: ScopeFrame, cutoff: Cutoff?) {
        let inner = newScope(parent: frame, covering: node.range)
        let updates = newScope(parent: inner, covering: Self.updateSection(of: node))
        var section = 0
        for child in node.children {
            switch child {
            case .token(let token) where token.kind == .symbol(.semicolon):
                section += 1
            case .node(let part) where part.kind == .argument && section == 0:
                bindSequentially([part], in: inner, cutoff: cutoff, kind: .loopVariable)
            case .node(let part) where part.kind == .argument:
                if let value = part.nodes.first { resolveExpression(value, in: updates, cutoff: cutoff) }
                guard let name = Self.argumentName(part) else { continue }
                if let loop = updates.variables[text(name)] ?? inner.variables[text(name)] {
                    use(name, .variable, .binding(loop.binding))
                } else {
                    bind(name, .variable, .loopVariable)
                    updates.variables[text(name)] = ScopeFrame.Variable(binding: at(name), firstIndex: -1,
                                                                        visibleFrom: part.range.end)
                }
            case .node(let part):
                resolveExpression(part, in: inner, cutoff: cutoff)
            default:
                break
            }
        }
    }

    /// A C-style `for`'s update section: its arguments after the second `;`.
    private static func updateSection(of node: SyntaxNode) -> SourceRange? {
        var section = 0
        var parts: [SyntaxNode] = []
        for child in node.children {
            switch child {
            case .token(let token) where token.kind == .symbol(.semicolon): section += 1
            case .node(let part) where part.kind == .argument && section == 2: parts.append(part)
            default: break
            }
        }
        guard let first = parts.first, let last = parts.last else { return nil }
        return SourceRange(start: first.range.start, end: last.range.end)
    }
}
