import Foundation

/// A function as a value: its definition (a `function` statement or a
/// function literal) and the frame it was defined in, which its body and
/// defaults see.
nonisolated struct FunctionValue: Equatable {

    /// A `functionDefinition` or `functionLiteral` node.
    let node: SyntaxNode
    let frame: EvaluationFrame
    /// The source the node is in, to write the function out.
    let source: SourceText

    /// The parameter nodes, in order.
    var parameters: [SyntaxNode] {
        node.nodes.first { $0.kind == .parameterList }?.nodes.filter { $0.kind == .parameter } ?? []
    }

    /// The body expression; `nil` when it is missing.
    var body: SyntaxNode? {
        guard let last = node.nodes.last, last.kind != .parameterList else { return nil }
        return last
    }

    /// The same definition, defined in the same frame.
    static func == (lhs: FunctionValue, rhs: FunctionValue) -> Bool {
        lhs.node.range == rhs.node.range && lhs.frame === rhs.frame
    }
}
