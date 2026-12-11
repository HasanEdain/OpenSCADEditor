import Foundation

/// Expressions, as OpenSCAD 2026.10.31 evaluates them.
nonisolated extension Evaluator {

    func evaluate(_ node: SyntaxNode, in frame: EvaluationFrame) throws -> Value {
        let parts = node.nodes
        switch node.kind {
        case .literal:
            return literal(node)
        case .name:
            return node.significantTokens.first.map { variable($0, in: frame) } ?? .undef
        case .parenthesized:
            return try parts.first.map { try evaluate($0, in: frame) } ?? .undef
        case .vector:
            return .vector(try parts.flatMap { try elements($0, in: frame) })
        case .range:
            return try range(parts, in: frame, at: node)
        case .index:
            guard let target = parts[safe: 0], let index = parts[safe: 1] else { return .undef }
            return Self.index(try evaluate(target, in: frame), try evaluate(index, in: frame))
        case .member:
            guard let object = parts.first, let member = node.significantTokens.last else { return .undef }
            return Self.member(try evaluate(object, in: frame), text(member))
        case .call:
            return try call(node, in: frame)
        case .unary:
            guard let unary = UnaryExpression(node) else { return .undef }
            return Value.unary(unary.operator, try evaluate(unary.operand, in: frame), warn: warner(at: node))
        case .binary:
            return try binary(node, in: frame)
        case .conditional:
            guard parts.count == 3 else { return .undef }
            return try evaluate(try evaluate(parts[0], in: frame).isTruthy ? parts[1] : parts[2], in: frame)
        case .letExpression, .assertExpression, .echoExpression:
            guard case .value(let value) = try tail(node, in: frame, calling: nil) else { return .undef }
            return value
        case .functionLiteral:
            return .function(FunctionValue(node: node, frame: frame, source: source))
        default:
            return .undef
        }
    }

    private func literal(_ node: SyntaxNode) -> Value {
        guard let token = node.significantTokens.first else { return .undef }
        let text = text(token)
        switch token.kind {
        case .number: return NumberLiteral.value(of: text).map(Value.number) ?? .undef
        case .string, .unterminatedString: return .string(StringLiteral.value(of: text))
        case .keyword(.true): return .bool(true)
        case .keyword(.false): return .bool(false)
        default: return .undef
        }
    }

    /// `&&` and `||` evaluate their right side only when it decides.
    private func binary(_ node: SyntaxNode, in frame: EvaluationFrame) throws -> Value {
        guard let binary = BinaryExpression(node) else { return .undef }
        let left = try evaluate(binary.left, in: frame)
        switch binary.operator {
        case .and: return .bool(left.isTruthy ? try evaluate(binary.right, in: frame).isTruthy : false)
        case .or: return .bool(left.isTruthy ? true : try evaluate(binary.right, in: frame).isTruthy)
        default: return Value.binary(binary.operator, left, try evaluate(binary.right, in: frame), warn: warner(at: node))
        }
    }

    /// `[begin : end]` or `[begin : step : end]`, of numbers. One that steps
    /// away from its end is empty, and OpenSCAD warns as it is made.
    private func range(_ parts: [SyntaxNode], in frame: EvaluationFrame, at node: SyntaxNode) throws -> Value {
        let values = try parts.map { try evaluate($0, in: frame).number }
        guard values.count == 2 || values.count == 3 else { return .undef }
        let numbers = values.compactMap { $0 }
        guard numbers.count == values.count, let begin = numbers.first, let end = numbers.last else { return .undef }
        let step = numbers.count == 3 ? numbers[1] : 1
        if step > 0, begin > end { warn("begin is greater than the end, but step is positive", at: node.range) }
        if step < 0, begin < end { warn("begin is smaller than the end, but step is negative", at: node.range) }
        return .range(RangeValue(begin: begin, step: step, end: end))
    }

    /// The elements `each` gives: as a `for` steps, but an object whole
    /// (`for` steps through its names; checked against 2026.10.31).
    func eachIterated(_ value: Value, at node: SyntaxNode) -> [Value] {
        if case .object = value { return [value] }
        return iterated(value, at: node)
    }

    /// A warning reported on `node`'s line.
    func warner(at node: SyntaxNode) -> Warn {
        { message in self.warn(message, at: node.range) }
    }

    /// The values a `for` or `each` steps through; none, with OpenSCAD's
    /// message, for a range with too many.
    func iterated(_ value: Value, at node: SyntaxNode) -> [Value] {
        if let items = value.iterated { return items }
        if case .range(let range) = value {
            warn("Bad range parameter in for statement: too many elements (\(range.count))", at: node.range)
        }
        return []
    }

    /// `value[index]`: a vector's element, a string's character or a range's
    /// part (begin, step, end), at the index's integer part; an object's
    /// member by a string; `undef` outside, and for any other pairing.
    static func index(_ value: Value, _ index: Value) -> Value {
        if case .object(let object) = value {
            guard case .string(let name) = index else { return .undef }
            return object[name] ?? .undef
        }
        guard let number = index.number, let position = Value.integer(number),
              let offset = Int(exactly: position) else { return .undef }
        switch value {
        case .vector(let elements): return elements[safe: offset] ?? .undef
        case .string(let text): return Array(text.unicodeScalars)[safe: offset].map { .string(String($0)) } ?? .undef
        case .range(let range): return range.parts[safe: offset].map(Value.number) ?? .undef
        default: return .undef
        }
    }

    /// `.x`, `.y`, `.z`: a vector's first three elements; an object's member
    /// of that name. `undef` otherwise, silently.
    static func member(_ value: Value, _ name: String) -> Value {
        if case .object(let object) = value { return object[name] ?? .undef }
        guard case .vector(let elements) = value, let offset = ["x", "y", "z"].firstIndex(of: name) else { return .undef }
        return elements[safe: offset] ?? .undef
    }

    /// A `let`, `assert` or `echo` expression's new bindings or check, and
    /// the expression it leads to.
    func prelude(_ node: SyntaxNode, in frame: EvaluationFrame) throws -> (body: SyntaxNode?, frame: EvaluationFrame) {
        let arguments = node.nodes.first { $0.kind == .argumentList }
        let body = node.nodes.last.flatMap { $0.kind == .argumentList ? nil : $0 }
        switch node.kind {
        case .letExpression, .comprehensionLet:
            let inner = EvaluationFrame(parent: frame)
            try bindSequentially(arguments?.nodes ?? [], in: inner)
            return (body, inner)
        case .assertExpression:
            try checkAssert(node, in: frame)
        default:
            try echo(node, in: frame)
        }
        return (body, frame)
    }

    /// `name = value, …` in order, each value seeing the names before it.
    func bindSequentially(_ arguments: [SyntaxNode], in frame: EvaluationFrame) throws {
        for argument in arguments where argument.kind == .argument {
            let value = try argument.nodes.first.map { try evaluate($0, in: frame) } ?? .undef
            guard let name = ScopeResolver.argumentName(argument) else { continue }
            frame.set(value, for: at(name), name: text(name))
        }
    }
}
