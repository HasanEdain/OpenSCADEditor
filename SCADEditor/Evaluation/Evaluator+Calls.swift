import Foundation

/// Function calls. A call in a function's tail position (through `?:`,
/// `let`, `assert` and `echo`) to the function itself loops rather than
/// nests, as OpenSCAD's does, so tail recursion runs past the depth limit,
/// up to `maximumTailCalls`.
nonisolated extension Evaluator {

    /// What a tail position yields: a value, or a call of the function
    /// being run, with its arguments and the frame they are evaluated in.
    enum Tail {
        case value(Value)
        case selfCall(arguments: SyntaxNode?, frame: EvaluationFrame, range: SourceRange)
    }

    /// `f(…)`: a function defined in the file, a built-in, or a variable
    /// holding a function literal.
    func call(_ node: SyntaxNode, in frame: EvaluationFrame) throws -> Value {
        guard let callee = node.nodes.first else { return .undef }
        let arguments = node.nodes.first { $0.kind == .argumentList }
        if callee.kind == .name, let token = callee.significantTokens.first, let use = use(at: token),
           use.namespace == .function {
            guard case .binding(let range) = use.resolution else {
                // OpenSCAD evaluates no argument of a function it doesn't know.
                if warnIfUnknown(token) { return .undef }
                return try builtin(use.name, arguments, in: frame, at: node.range)
            }
            guard let function = try function(for: range, in: frame) else { return .undef }
            return try invoke(function, arguments, from: frame, name: use.name, at: node.range)
        }
        let name = callee.kind == .name ? callee.significantTokens.first.map(text) : nil
        let value = try evaluate(callee, in: frame)
        guard case .function(let function) = value else {
            if let name {
                warn("Ignoring unknown function '\(name)'", at: node.range)
            } else {
                warn("Can't call function on \(value.typeName)", at: node.range)
            }
            return .undef
        }
        return try invoke(function, arguments, from: frame, name: name ?? "", at: node.range)
    }

    func invoke(_ function: FunctionValue, _ arguments: SyntaxNode?, from caller: EvaluationFrame,
                name: String, at range: SourceRange) throws -> Value {
        guard callDepth < Self.maximumCallDepth else {
            throw EvaluationError(message: EvaluationError.recursion(name), range: range)
        }
        callDepth += 1
        defer { callDepth -= 1 }
        var frame = try bind(function.parameters, definedIn: function.frame, in: function.source, includes: [],
                             arguments, from: caller, at: range)
        // The body runs in its own file; a self-call's arguments are in it too.
        return try inSource(function.source, includes: []) {
            var calls = 1
            while true {
                guard let body = function.body else { return .undef }
                switch try tail(body, in: frame, calling: function) {
                case .value(let value):
                    return value
                case .selfCall(let next, let argumentFrame, let callRange):
                    calls += 1
                    guard calls <= Self.maximumTailCalls else {
                        throw EvaluationError(message: EvaluationError.recursion(name), range: callRange)
                    }
                    frame = try bind(function.parameters, definedIn: function.frame, in: function.source, includes: [],
                                     next, from: argumentFrame, at: callRange)
                }
            }
        }
    }

    /// Evaluates `node` in tail position of `function` (`nil` outside one).
    func tail(_ node: SyntaxNode, in frame: EvaluationFrame, calling function: FunctionValue?) throws -> Tail {
        switch node.kind {
        case .parenthesized:
            guard let inner = node.nodes.first else { return .value(.undef) }
            return try tail(inner, in: frame, calling: function)
        case .conditional:
            let parts = node.nodes
            guard parts.count == 3 else { return .value(.undef) }
            return try tail(try evaluate(parts[0], in: frame).isTruthy ? parts[1] : parts[2], in: frame, calling: function)
        case .letExpression, .assertExpression, .echoExpression:
            let (body, inner) = try prelude(node, in: frame)
            guard let body else { return .value(.undef) }
            return try tail(body, in: inner, calling: function)
        case .call:
            if let function, let callee = node.nodes.first, callee.kind == .name,
               let token = callee.significantTokens.first, let use = use(at: token), use.namespace == .function,
               case .binding(let range) = use.resolution, try self.function(for: range, in: frame) == function {
                return .selfCall(arguments: node.nodes.first { $0.kind == .argumentList }, frame: frame, range: node.range)
            }
            return .value(try evaluate(node, in: frame))
        default:
            return .value(try evaluate(node, in: frame))
        }
    }

    /// A frame for one call of a function or module: each parameter's value
    /// from its named argument, else its position's, else its default
    /// (evaluated where it was defined, in `definitionSource`), else
    /// `undef`; and the `$` variables the call passes. The arguments are
    /// evaluated in the caller's file, where the call is. Warns, at `range`,
    /// as OpenSCAD does about arguments that set no parameter or one already set.
    func bind(_ parameters: [SyntaxNode], definedIn definition: EvaluationFrame, in definitionSource: SourceText,
              includes definitionIncludes: [SourceFileID], _ list: SyntaxNode?,
              from caller: EvaluationFrame, invocation: ModuleInvocation? = nil,
              at range: SourceRange) throws -> EvaluationFrame {
        let (positional, named) = try arguments(list, in: caller)
        let parameterNames = inSource(definitionSource, includes: definitionIncludes) {
            parameters.compactMap { $0.significantTokens.first.map(text) }
        }
        warnAboutArguments(positional: positional.count, named: named.map(\.name), parameters: parameterNames, at: range)
        return try inSource(definitionSource, includes: definitionIncludes) {
            try parameterFrame(parameters, definedIn: definition, positional: positional, named: named,
                               from: caller, invocation: invocation)
        }
    }

    /// The parameters' frame, in the definition's file.
    private func parameterFrame(_ parameters: [SyntaxNode], definedIn definition: EvaluationFrame,
                                positional: [Value], named: [(name: String, value: Value)],
                                from caller: EvaluationFrame, invocation: ModuleInvocation?) throws -> EvaluationFrame {
        let frame = EvaluationFrame(parent: definition, caller: caller, invocation: invocation)
        var parameterNames: Set<String> = []
        for (position, parameter) in parameters.enumerated() {
            guard let token = parameter.significantTokens.first else { continue }
            let name = text(token)
            parameterNames.insert(name)
            let value: Value
            if let argument = named.last(where: { $0.name == name }) {
                value = argument.value
            } else if let argument = positional[safe: position] {
                value = argument
            } else if let fallback = parameter.nodes.first {
                value = try evaluate(fallback, in: definition)
            } else {
                value = .undef
            }
            frame.set(value, for: at(token), name: name)
        }
        for argument in named where argument.name.hasPrefix("$") && !parameterNames.contains(argument.name) {
            frame.setSpecial(argument.value, name: argument.name)
        }
        return frame
    }

    func warnAboutArguments(positional: Int, named: [String], parameters: [String], at range: SourceRange) {
        if positional > parameters.count { warn("Too many unnamed arguments supplied", at: range) }
        for name in named where !name.hasPrefix("$") {
            guard let position = parameters.firstIndex(of: name) else {
                warn("variable \"\(name)\" not specified as parameter", at: range)
                continue
            }
            if position < positional { warn("argument \"\(name)\" overrides positional argument", at: range) }
        }
    }

    /// A call's argument values, unnamed in order and named by name.
    func arguments(_ list: SyntaxNode?, in frame: EvaluationFrame) throws
        -> (positional: [Value], named: [(name: String, value: Value)]) {
        var positional: [Value] = []
        var named: [(name: String, value: Value)] = []
        for argument in try orderedArguments(list, in: frame) {
            if let name = argument.name {
                named.append((name, argument.value))
            } else {
                positional.append(argument.value)
            }
        }
        return (positional, named)
    }

    /// Each argument's value, with its name if it has one, in the order written.
    func orderedArguments(_ list: SyntaxNode?, in frame: EvaluationFrame) throws -> [ObjectFunctions.Argument] {
        try (list?.nodes ?? []).filter { $0.kind == .argument }.map { argument in
            let value = try argument.nodes.first.map { try evaluate($0, in: frame) } ?? .undef
            return ObjectFunctions.Argument(name: ScopeResolver.argumentName(argument).map(text), value: value)
        }
    }
}
