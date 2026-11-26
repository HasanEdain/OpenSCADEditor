import Foundation

/// An expression written as OpenSCAD 2026.10.31 writes it back in its
/// messages, such as a failed assert's (checked by running it): every
/// binary and conditional in parentheses, grouping parentheses and unary
/// `+` dropped, numbers in OpenSCAD's format, and a comprehension's
/// elements in its own spacing, `[for(i = [0 : 3]) (i)]`.
nonisolated struct ExpressionPrinter {

    let source: SourceText

    func string(_ node: SyntaxNode) -> String {
        let parts = node.nodes
        switch node.kind {
        case .literal: return literal(node)
        case .name: return text(node)
        case .parenthesized: return parts.first.map(string) ?? ""
        case .vector: return "[" + parts.map(string).joined(separator: ", ") + "]"
        case .range: return "[" + parts.map(string).joined(separator: " : ") + "]"
        case .index: return string(parts[safe: 0]) + "[" + string(parts[safe: 1]) + "]"
        case .member: return string(parts[safe: 0]) + "." + (node.significantTokens.last.map(tokenText) ?? "")
        case .call: return string(parts[safe: 0]) + arguments(parts[safe: 1])
        case .unary: return unary(node)
        case .binary:
            guard let binary = BinaryExpression(node) else { return "" }
            return "(\(string(binary.left)) \(binary.operator.rawValue) \(string(binary.right)))"
        case .conditional:
            return "(\(string(parts[safe: 0])) ? \(string(parts[safe: 1])) : \(string(parts[safe: 2])))"
        case .letExpression, .comprehensionLet:
            return "let" + arguments(parts[safe: 0]) + " " + string(parts[safe: 1])
        case .assertExpression, .echoExpression:
            let keyword = node.kind == .assertExpression ? "assert" : "echo"
            let body = parts.count > 1 ? " " + string(parts[1]) : ""
            return keyword + arguments(parts[safe: 0]) + body
        case .functionLiteral:
            let parameters = parts.first?.nodes.filter { $0.kind == .parameter }.map(argument) ?? []
            return "function(" + parameters.joined(separator: ", ") + ") " + string(parts[safe: 1])
        case .comprehensionFor:
            let bindings = parts.dropLast().filter { $0.kind == .argument }.map(argument)
            return "for(" + bindings.joined(separator: ", ") + ") (" + string(parts.last) + ")"
        case .comprehensionCFor:
            return cFor(node)
        case .comprehensionIf:
            let otherwise = parts.count > 2 ? " else (" + string(parts[2]) + ")" : ""
            return "if(" + string(parts[safe: 0]) + ") (" + string(parts[safe: 1]) + ")" + otherwise
        case .comprehensionEach:
            return "each (" + string(parts.first) + ")"
        default:
            return text(node)
        }
    }

    private func string(_ node: SyntaxNode?) -> String {
        node.map(string) ?? ""
    }

    private func literal(_ node: SyntaxNode) -> String {
        guard let token = node.significantTokens.first else { return "" }
        let text = tokenText(token)
        switch token.kind {
        case .number: return NumberLiteral.value(of: text).map(NumberFormat.string) ?? text
        case .string: return Self.escaped(StringLiteral.value(of: text))
        default: return text
        }
    }

    private func unary(_ node: SyntaxNode) -> String {
        guard let unary = UnaryExpression(node) else { return "" }
        let operand = string(unary.operand)
        return unary.operator == .plus ? operand : unary.operator.rawValue + operand
    }

    /// `(a, name = b)`, for calls, `let` and `assert`.
    private func arguments(_ list: SyntaxNode?) -> String {
        "(" + (list?.nodes.filter { $0.kind == .argument }.map(argument) ?? []).joined(separator: ", ") + ")"
    }

    /// `value`, or `name = value`: an argument, a binding or a parameter.
    private func argument(_ node: SyntaxNode) -> String {
        let value = node.nodes.first.map(string)
        guard let name = node.significantTokens.first(where: { $0.kind == .identifier || $0.kind == .specialVariable })
        else { return value ?? "" }
        return value.map { "\(tokenText(name)) = \($0)" } ?? tokenText(name)
    }

    /// `for(init;condition;update) element`, without spaces or parentheses.
    private func cFor(_ node: SyntaxNode) -> String {
        var sections: [[String]] = [[]]
        for child in node.children.dropFirst() {
            switch child {
            case .token(let token) where token.kind == .symbol(.semicolon): sections.append([])
            case .node(let part) where part.range != node.nodes.last?.range:
                sections[sections.count - 1].append(part.kind == .argument ? argument(part) : string(part))
            default: break
            }
        }
        return "for(" + sections.map { $0.joined(separator: ", ") }.joined(separator: ";") + ") " + string(node.nodes.last)
    }

    /// `"…"` with `"`, `\` and the control characters OpenSCAD escapes.
    static func escaped(_ text: String) -> String {
        var result = "\""
        for scalar in text.unicodeScalars {
            switch scalar {
            case "\"": result += "\\\""
            case "\\": result += "\\\\"
            case "\n": result += "\\n"
            case "\t": result += "\\t"
            case "\r": result += "\\r"
            default: result.unicodeScalars.append(scalar)
            }
        }
        return result + "\""
    }

    /// A node's source with its trivia, as a fallback.
    private func text(_ node: SyntaxNode) -> String {
        node.significantTokens.map(tokenText).joined()
    }

    private func tokenText(_ token: Token) -> String {
        source.string(in: token.range)
    }
}
