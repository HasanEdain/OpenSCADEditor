import Foundation

nonisolated extension ScopeResolution {

    /// The parameters of the function or module whose name is at
    /// `location`, in order, from its file's tree; `nil` when no definition
    /// is there. What completing a call of it inserts.
    nonisolated func parameterNames(of location: FileRange) -> [String]? {
        guard let tree = trees[location.file],
              let definition = Self.definition(named: location.range, in: tree.root) else { return nil }
        let parameters = definition.nodes.first { $0.kind == .parameterList }?.nodes.filter { $0.kind == .parameter } ?? []
        return parameters.compactMap { $0.significantTokens.first.map { tree.source.string(in: $0.range) } }
    }

    private nonisolated static func definition(named range: SourceRange, in node: SyntaxNode) -> SyntaxNode? {
        if node.kind == .functionDefinition || node.kind == .moduleDefinition,
           node.significantTokens.dropFirst().first?.range == range {
            return node
        }
        // Only a node holding the name can hold its definition.
        for child in node.nodes where child.range.start <= range.start && range.end <= child.range.end {
            if let found = definition(named: range, in: child) { return found }
        }
        return nil
    }
}
