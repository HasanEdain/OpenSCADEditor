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
            let inner = ScopeFrame(parent: frame)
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
            let inner = ScopeFrame(parent: frame)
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
        var calleeParameters: [String: SourceRange]?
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
                                   parameters: [String: SourceRange]?) {
        for argument in list.nodes where argument.kind == .argument {
            if let name = Self.argumentName(argument), let parameter = parameters?[text(name)] {
                use(name, .variable, .binding(parameter))
            }
            if let value = argument.nodes.first { resolveExpression(value, in: frame, cutoff: cutoff) }
        }
    }

    /// `name = value, …` binding in order: each value sees the names bound
    /// before it, but not its own, so `let(i = i + 5)` reads the outer `i`.
    mutating func bindSequentially(_ arguments: [SyntaxNode], in frame: ScopeFrame, cutoff: Cutoff?,
                                   kind: Binding.Kind) {
        for argument in arguments where argument.kind == .argument {
            if let value = argument.nodes.first { resolveExpression(value, in: frame, cutoff: cutoff) }
            guard let name = Self.argumentName(argument) else { continue }
            bind(name, .variable, kind)
            frame.variables[text(name)] = ScopeFrame.Variable(binding: name.range, firstIndex: -1)
        }
    }

    /// `function(params) body`: defaults where the literal is, the body later,
    /// when called, so it sees its whole scope.
    private mutating func resolveFunctionLiteral(_ node: SyntaxNode, in frame: ScopeFrame, cutoff: Cutoff?) {
        let scope = ScopeFrame(parent: frame, isDefinition: true)
        for parameter in node.nodes.first(where: { $0.kind == .parameterList })?.nodes ?? []
        where parameter.kind == .parameter {
            guard let name = parameter.significantTokens.first else { continue }
            if let value = parameter.nodes.first { resolveExpression(value, in: frame, cutoff: cutoff) }
            bind(name, .variable, .parameter)
            scope.variables[text(name)] = ScopeFrame.Variable(binding: name.range, firstIndex: -1)
        }
        if let body = node.nodes.last, body.kind != .parameterList { resolveExpression(body, in: scope, cutoff: nil) }
    }

    /// `for (init; condition; update) element`: the init bindings are the
    /// loop's variables; the update reassigns them.
    private mutating func resolveCStyleFor(_ node: SyntaxNode, in frame: ScopeFrame, cutoff: Cutoff?) {
        let inner = ScopeFrame(parent: frame)
        var section = 0
        for child in node.children {
            switch child {
            case .token(let token) where token.kind == .symbol(.semicolon):
                section += 1
            case .node(let part) where part.kind == .argument && section == 0:
                bindSequentially([part], in: inner, cutoff: cutoff, kind: .loopVariable)
            case .node(let part) where part.kind == .argument:
                if let name = Self.argumentName(part) {
                    use(name, .variable, lookupVariable(text(name), from: inner, cutoff: cutoff))
                }
                if let value = part.nodes.first { resolveExpression(value, in: inner, cutoff: cutoff) }
            case .node(let part):
                resolveExpression(part, in: inner, cutoff: cutoff)
            default:
                break
            }
        }
    }
}
