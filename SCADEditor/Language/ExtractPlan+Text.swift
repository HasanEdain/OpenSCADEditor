import Foundation

nonisolated extension ExtractPlan {

    /// Where the line holding `offset` starts.
    static func lineStart(of offset: SourceOffset, in source: SourceText) -> SourceOffset {
        let bytes = source.bytes
        var start = min(offset.utf8, bytes.count)
        while start > 0, bytes[start - 1] != UInt8(ascii: "\n") { start -= 1 }
        return SourceOffset(utf8: start)
    }

    /// The text of `range`, its later lines without the indentation of the
    /// line it starts on, so it can be indented afresh in the new definition.
    static func dedented(_ range: SourceRange, in source: SourceText) -> String {
        let bytes = source.bytes
        let start = lineStart(of: range.start, in: source)
        let lead = String(decoding: bytes[start.utf8 ..< range.start.utf8], as: UTF8.self)
        let indent = lead.allSatisfy { $0 == " " || $0 == "\t" } ? lead : ""
        let text = String(decoding: bytes[range.start.utf8 ..< range.end.utf8], as: UTF8.self)
        let lines = text.split(separator: "\n", omittingEmptySubsequences: false)
        return lines.enumerated().map { index, line in
            index > 0 && line.hasPrefix(indent) ? String(line.dropFirst(indent.count)) : String(line)
        }.joined(separator: "\n")
    }

    /// The value of the assignment `binding` written as a literal, when its
    /// expression is literals only (`2 * 3` gives `6`); `nil` otherwise.
    static func constant(of binding: FileRange, in resolution: ScopeResolution, tree: SyntaxTree) -> String? {
        guard resolution.binding(at: binding)?.kind == .assignment else { return nil }
        var value: SyntaxNode?
        tree.root.walk { node in
            if node.kind == .assignment, node.range.start == binding.range.start { value = node.nodes.last }
        }
        guard let value, isLiteralOnly(value) else { return nil }
        let evaluator = Evaluator(tree, resolution: resolution, preview: true)
        return (try? evaluator.evaluate(value, in: evaluator.root))?.literalText
    }

    /// Whether `node` is made of literals and operators only: no names, calls or ranges.
    private static func isLiteralOnly(_ node: SyntaxNode) -> Bool {
        var only = true
        node.walk { if !literalKinds.contains($0.kind) { only = false } }
        return only
    }

    private static let literalKinds: Set<SyntaxKind> = [.literal, .parenthesized, .vector, .unary, .binary, .conditional]
}
