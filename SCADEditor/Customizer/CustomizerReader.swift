import Foundation

/// A file's customizer parameters, read as OpenSCAD 2026.10.31 reads them
/// (`Spikes/CustomizerReading.md`, checked by `CustomizerReaderTests` against
/// its own export): each top-level assignment of a literal (a number, a
/// boolean, a string, a vector of numbers) that ends before the file's first
/// `{` outside a comment (one in a string counts), with the control its
/// comment on the same line gives (`CustomizerAnnotation`).
///
/// Comments between statements set the rest: a `/* [Group] */` starts a
/// group (`[Hidden]` hides what follows), any other block comment ends it, so
/// what follows has none; the line comment just above, with no blank line
/// between, is the caption, its last line only. A name assigned again is
/// the last assignment's, in the first one's place.
nonisolated enum CustomizerReader {

    static let defaultGroup = "Parameters"
    static let hiddenGroup = "Hidden"

    /// None for a file with a syntax error, which OpenSCAD can't read;
    /// `evenWithErrors` reads past them, for editing a value while another
    /// line is half typed.
    static func parameters(in tree: SyntaxTree, evenWithErrors: Bool = false) -> [CustomizerParameter] {
        guard evenWithErrors || tree.diagnostics.isEmpty else { return [] }
        let source = tree.source, cutoff = firstBrace(in: tree)
        var walk = Walk()
        for child in tree.root.children {
            switch child {
            case .token(let token): walk.read(token, in: source)
            case .node(let node):
                guard node.range.end <= cutoff else { return walk.found }
                walk.read(node, in: source)
            }
        }
        return walk.found
    }

    /// The parameters to show for `tree`: its own, or `previous` while it has
    /// a syntax error, so the panel doesn't empty as a statement is typed.
    static func parameters(in tree: SyntaxTree, keeping previous: [CustomizerParameter]) -> [CustomizerParameter] {
        tree.diagnostics.isEmpty ? parameters(in: tree) : previous
    }

    /// Where the first `{` outside a comment is: a brace token, or a string holding one.
    private static func firstBrace(in tree: SyntaxTree) -> SourceOffset {
        tree.root.tokens.first { token in
            token.kind == .symbol(.openBrace)
                || (token.kind == .string || token.kind == .unterminatedString) && tree.source.string(in: token.range).contains("{")
        }?.range.start ?? tree.source.end
    }

    /// The state a walk over the top level carries from comment to statement.
    private struct Walk {
        var found: [CustomizerParameter] = []
        var group: String? = CustomizerReader.defaultGroup
        var caption: String?
        /// The parameter just read, while its line's comment may still come.
        var awaiting: (index: Int, value: CustomizerParameter.Value)?

        mutating func read(_ token: Token, in source: SourceText) {
            let text = source.string(in: token.range)
            switch token.kind {
            case .whitespace:
                guard text.contains("\n") else { return }
                awaiting = nil
                if text.filter({ $0 == "\n" }).count > 1 { caption = nil }
            case .lineComment:
                let comment = String(text.dropFirst(2))
                if let (index, value) = awaiting, let parameter = found[safe: index] {
                    found[index] = parameter.annotated(CustomizerAnnotation.control(for: value, comment: comment))
                    awaiting = nil
                } else {
                    caption = comment.trimmingCharacters(in: .whitespaces)
                }
            case .blockComment:
                let inner = text.dropFirst(2).dropLast(2).trimmingCharacters(in: .whitespacesAndNewlines)
                group = inner.hasPrefix("[") && inner.hasSuffix("]")
                    ? inner.dropFirst().dropLast().trimmingCharacters(in: .whitespaces) : nil
                caption = nil
                awaiting = nil
            default:
                break
            }
        }

        mutating func read(_ node: SyntaxNode, in source: SourceText) {
            defer { caption = nil }
            awaiting = nil
            guard node.kind == .assignment, group != CustomizerReader.hiddenGroup,
                  let name = node.significantTokens.first, let expression = node.nodes.first,
                  let value = CustomizerReader.literal(expression, in: source) else { return }
            let parameter = CustomizerParameter(name: source.string(in: name.range), initial: value,
                                                control: CustomizerAnnotation.control(for: value, comment: nil),
                                                group: group, caption: caption, valueRange: expression.range)
            // Assigned again: the last wins whole, in the first one's place.
            if let index = found.firstIndex(where: { $0.name == parameter.name }) {
                found[index] = parameter
                awaiting = (index, value)
            } else {
                awaiting = (found.count, value)
                found.append(parameter)
            }
        }
    }

    /// The value `node` writes, if it is a literal a parameter can hold.
    static func literal(_ node: SyntaxNode, in source: SourceText) -> CustomizerParameter.Value? {
        switch node.kind {
        case .literal:
            guard let token = node.significantTokens.first else { return nil }
            let text = source.string(in: token.range)
            switch token.kind {
            case .number: return NumberLiteral.value(of: text).map { .number($0) }
            case .string: return .string(StringLiteral.value(of: text))
            case .keyword(.true): return .boolean(true)
            case .keyword(.false): return .boolean(false)
            default: return nil
            }
        case .unary:
            guard let unary = UnaryExpression(node), unary.operator == .minus,
                  case .number(let number) = literal(unary.operand, in: source) else { return nil }
            return .number(-number)
        case .vector:
            let numbers = node.nodes.map { element -> Double? in
                if case .number(let number) = literal(element, in: source) { return number }
                return nil
            }
            guard !numbers.contains(nil) else { return nil }
            return .vector(numbers.compactMap { $0 })
        default:
            return nil
        }
    }
}

nonisolated extension CustomizerParameter {

    /// This parameter with `control` in place of its own.
    func annotated(_ control: Control) -> CustomizerParameter {
        CustomizerParameter(name: name, initial: initial, control: control, group: group, caption: caption,
                            valueRange: valueRange)
    }
}
