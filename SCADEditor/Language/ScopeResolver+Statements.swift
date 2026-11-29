import Foundation

/// Statements: scopes, definitions, calls and control flow.
nonisolated extension ScopeResolver {

    /// Declares a statement list's definitions in `frame`, then resolves its
    /// statements in order. Bare blocks are opened up and included files
    /// spliced in first, so each statement is resolved in its own file.
    mutating func resolveStatements(_ nodes: [SyntaxNode], in frame: ScopeFrame) {
        let outer = (source, includes)
        let statements = expanded(nodes)
        for (index, statement) in statements.enumerated() {
            (source, includes) = (statement.source, statement.includes)
            declare(statement.node, at: index, in: frame)
        }
        for (index, statement) in statements.enumerated() {
            (source, includes) = (statement.source, statement.includes)
            resolve(statement.node, at: index, in: frame)
        }
        (source, includes) = outer
    }

    /// The first pass: assignments, and functions and modules with their
    /// parameters, so later uses and calls before a definition both find it.
    private mutating func declare(_ statement: SyntaxNode, at index: Int, in frame: ScopeFrame) {
        let tokens = statement.significantTokens
        switch statement.kind {
        case .assignment:
            if let name = tokens.first { assign(name, at: index, in: frame) }
        case .functionDefinition, .moduleDefinition:
            guard tokens.count >= 2, tokens[1].kind == .identifier else { return }
            let isFunction = statement.kind == .functionDefinition
            bind(tokens[1], isFunction ? .function : .module, isFunction ? .function : .module)
            if isFunction { frame.functions[text(tokens[1])] = at(tokens[1]) } else { frame.modules[text(tokens[1])] = at(tokens[1]) }
            var named: [String: FileRange] = [:]
            for parameter in parameterNodes(of: statement) {
                guard let name = parameter.significantTokens.first else { continue }
                bind(name, .variable, .parameter)
                named[text(name)] = at(name)
            }
            parameters[at(tokens[1])] = named
        case .modifier:
            if let inner = statement.nodes.first { declare(inner, at: index, in: frame) }
        case .useStatement:
            use(statement, in: frame)
        default:
            break
        }
    }

    /// The second pass, for one statement at position `index` of `frame`.
    private mutating func resolve(_ statement: SyntaxNode, at index: Int, in frame: ScopeFrame) {
        switch statement.kind {
        case .assignment:
            if let value = statement.nodes.first {
                let cutoff = Cutoff(frame: frame, index: index)
                cutoffs.append((source.file, value.range, cutoff))
                resolveExpression(value, in: frame, cutoff: cutoff)
            }
        case .functionDefinition, .moduleDefinition:
            resolveDefinition(statement, in: frame)
        case .moduleCall:
            guard let callee = statement.significantTokens.first else { return }
            let module = lookupModule(text(callee), from: frame)
            use(callee, .module, module.map(NameUse.Resolution.binding) ?? .unresolved)
            if module == nil, text(callee) == BuiltinNames.loopModule {
                resolveLoop(statement, in: frame, kind: .loopVariable)
                return
            }
            if let arguments = statement.nodes.first(where: { $0.kind == .argumentList }) {
                resolveArguments(arguments, in: frame, cutoff: nil, parameters: module.flatMap { parameters[$0] })
            }
            if let child = statement.nodes.last, child.kind != .argumentList {
                resolveChild(child, in: newScope(parent: frame, isCallScope: true, covering: child.range))
            }
        case .forStatement, .letStatement:
            resolveLoop(statement, in: frame, kind: statement.kind == .forStatement ? .loopVariable : .letVariable)
        case .assertStatement, .echoStatement:
            if let arguments = statement.nodes.first(where: { $0.kind == .argumentList }) {
                resolveArguments(arguments, in: frame, cutoff: nil, parameters: nil)
            }
            if let child = statement.nodes.last, child.kind != .argumentList { resolveChild(child, in: frame) }
        case .ifStatement:
            let parts = statement.nodes
            if let condition = parts.first { resolveExpression(condition, in: frame, cutoff: nil) }
            for part in parts.dropFirst() {
                if part.kind == .elseClause {
                    if let child = part.nodes.first { resolveChild(child, in: frame) }
                } else {
                    resolveChild(part, in: frame)
                }
            }
        case .modifier:
            if let inner = statement.nodes.first { resolve(inner, at: index, in: frame) }
        default:
            break
        }
    }

    /// `for`, `let` or `intersection_for`: its arguments bound in order, in a
    /// scope its child sees.
    private mutating func resolveLoop(_ statement: SyntaxNode, in frame: ScopeFrame, kind: Binding.Kind) {
        let inner = newScope(parent: frame, covering: statement.range)
        if let arguments = statement.nodes.first(where: { $0.kind == .argumentList }) {
            bindSequentially(arguments.nodes, in: inner, cutoff: nil, kind: kind)
        }
        if let child = statement.nodes.last, child.kind != .argumentList { resolveChild(child, in: inner) }
    }

    /// A function or module: defaults in the scope around it, the body in a
    /// scope holding the parameters.
    private mutating func resolveDefinition(_ definition: SyntaxNode, in frame: ScopeFrame) {
        let body = definition.nodes.last.flatMap { $0.kind == .parameterList ? nil : $0 }
        let scope = newScope(parent: frame, isCallScope: true, covering: body?.range)
        for parameter in parameterNodes(of: definition) {
            guard let name = parameter.significantTokens.first else { continue }
            if let value = parameter.nodes.first { resolveExpression(value, in: frame, cutoff: nil) }
            scope.variables[text(name)] = ScopeFrame.Variable(binding: at(name), firstIndex: -1)
        }
        guard let body else { return }
        if definition.kind == .functionDefinition {
            resolveExpression(body, in: scope, cutoff: nil)
        } else {
            resolveChild(body, in: scope)
        }
    }

    /// What follows a call, `if` or `for`: a block makes a new scope, and
    /// an included file's statements are spliced in where the `include` is.
    mutating func resolveChild(_ child: SyntaxNode, in frame: ScopeFrame) {
        if child.kind == .block {
            resolveStatements(child.nodes, in: newScope(parent: frame, covering: child.range))
        } else if child.runsAsScope {
            resolveStatements([child], in: frame)
        } else {
            resolve(child, at: 0, in: frame)
        }
    }

    private func parameterNodes(of definition: SyntaxNode) -> [SyntaxNode] {
        definition.nodes.first { $0.kind == .parameterList }?.nodes.filter { $0.kind == .parameter } ?? []
    }
}
