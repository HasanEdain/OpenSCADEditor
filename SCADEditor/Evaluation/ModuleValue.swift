import Foundation

/// A module definition and the frame it was defined in, which its body and
/// defaults see, with the file it is in and the files included around it.
nonisolated struct ModuleValue {

    /// A `moduleDefinition` node.
    let node: SyntaxNode
    let frame: EvaluationFrame
    let source: SourceText
    let includes: [SourceFileID]

    /// The parameter nodes, in order.
    var parameters: [SyntaxNode] {
        node.nodes.first { $0.kind == .parameterList }?.nodes.filter { $0.kind == .parameter } ?? []
    }

    /// The body statement; `nil` when it is missing.
    var body: SyntaxNode? {
        guard let last = node.nodes.last, last.kind != .parameterList else { return nil }
        return last
    }
}
