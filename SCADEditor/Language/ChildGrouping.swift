import Foundation

/// Whether wrapping a run of sibling statements in one module call keeps the
/// model: the run becomes one child of the call holding it, which matters
/// only where that call treats its children apart. Children are read as
/// OpenSCAD reads them (measured on 2026.10.31): a bare block's statements
/// are its parent's children, and a statement is certainly a child, never
/// one, or maybe one, as `Presence` says.
nonisolated enum ChildGrouping {

    /// Whether a statement makes a child of the call holding it.
    enum Presence: Equatable, Sendable {
        /// An assignment, a definition, `;`: never a child.
        case never
        /// A module call, `for`, `let`, or one under `#`: a child, empty or not.
        case certain
        /// `if`, `echo`, `assert`, or one under `%`, `*` or `!`: a child, or
        /// nothing, as the file runs.
        case maybe
    }

    /// How a call treats its children.
    enum Treatment: Equatable, Sendable {
        /// It unions them, so how they are grouped changes nothing.
        case unions
        /// `difference()`: its first child apart from the rest, which it unions.
        case difference
        /// It treats each apart, or can't be seen to; the name for the refusal.
        case separates(String)
    }

    /// Why a run can't become one child.
    enum Refusal: Error, Equatable, Sendable {
        /// It holds, or comes before, a `difference()`'s first child.
        case firstOfDifference
        /// The call named treats its children apart.
        case separates(String)

        var message: String {
            switch self {
            case .firstOfDifference:
                "`difference()` cuts its later children from its first; wrapped here, its first child would change"
            case .separates(let name): "`\(name)()` treats its children apart; wrapped here, they would change"
            }
        }
    }

    /// Why wrapping `run`, sibling statements of `tree`'s file, in one call
    /// would change the model; `nil` when it wouldn't.
    static func refusal(wrapping run: [SyntaxNode], in tree: SyntaxTree, resolution: ScopeResolution) -> Refusal? {
        guard let first = run.first, let container = container(of: first, in: tree.root),
              let children = container.childStatement.map({ flattened([$0]) }) else { return nil }
        let wrapped = flattened(run).map(presence).filter { $0 != .never }
        let isOneCertain = wrapped == [.certain]
        switch treatment(of: container, in: resolution) {
        case .unions:
            return nil
        case .difference:
            let before = children.filter { $0.range.end <= first.range.start }.map(presence).filter { $0 != .never }
            if before.contains(.certain) { return nil }
            if before.isEmpty, isOneCertain { return nil }
            return .firstOfDifference
        case .separates(let name):
            return isOneCertain ? nil : .separates(name)
        }
    }

    /// The module call whose children `statement` is among, through any bare
    /// blocks; `nil` under anything else (a definition, `if`, `for`, the file).
    static func container(of statement: SyntaxNode, in root: SyntaxNode) -> SyntaxNode? {
        guard var path = root.ancestors(of: statement) else { return nil }
        while let parent = path.popLast() {
            if parent.kind == .moduleCall { return parent }
            guard parent.kind == .block, let above = path.last else { return nil }
            if above.kind == .moduleCall { return above }
            guard above.kind == .block else { return nil }
        }
        return nil
    }

    /// `statements` with each bare block replaced by its own, as OpenSCAD
    /// makes them its parent's children.
    static func flattened(_ statements: [SyntaxNode]) -> [SyntaxNode] {
        statements.flatMap { node -> [SyntaxNode] in
            node.kind == .block ? flattened(node.nodes.filter(\.isStatement)) : [node]
        }
    }

    static func presence(of statement: SyntaxNode) -> Presence {
        switch statement.kind {
        case .assignment, .moduleDefinition, .functionDefinition, .emptyStatement, .useStatement, .includeStatement:
            return .never
        case .moduleCall, .forStatement, .letStatement:
            return .certain
        case .modifier:
            let isHash = statement.significantTokens.first?.kind == .symbol(.hash)
            guard isHash, let inner = statement.childStatement else { return .maybe }
            return presence(of: inner)
        default:
            return .maybe
        }
    }
}
