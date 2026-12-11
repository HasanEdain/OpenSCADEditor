import Foundation

/// Whether wrapping a run of sibling statements in one module call keeps the
/// model: the run becomes one child of the call holding it, which matters
/// only where that call treats its children apart, or, under `lazy-union`,
/// at the top level. Children are read as OpenSCAD reads them (measured on
/// 2026.10.31): what passes its children up is in `place(of:in:lazyUnion:)`,
/// and a statement is certainly a child, never one, or maybe one, as
/// `Presence` says.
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
        /// Under `lazy-union`, each top-level child is an object of its own.
        case topLevel

        var message: String {
            switch self {
            case .firstOfDifference:
                "`difference()` cuts its later children from its first; wrapped here, its first child would change"
            case .separates(let name): "`\(name)()` treats its children apart; wrapped here, they would change"
            case .topLevel:
                "with `lazy-union`, each top-level child is an object of its own; wrapped here, they would be joined"
            }
        }
    }

    /// Why wrapping `run`, sibling statements of `tree`'s file, in one call
    /// would change the model; `nil` when it wouldn't. `depth` counts the
    /// module bodies being read on the way, a recursive module's included.
    static func refusal(wrapping run: [SyntaxNode], in tree: SyntaxTree, resolution: ScopeResolution,
                        depth: Int = 0) -> Refusal? {
        let lazyUnion = resolution.features.contains(lazyUnionFeature)
        guard let first = run.first, let place = place(of: first, in: tree.root, lazyUnion: lazyUnion) else { return nil }
        let presence = { (statement: SyntaxNode) in
            Self.presence(of: statement, lazyUnion: lazyUnion, file: tree.source.file, resolution: resolution)
        }
        let wrapped = flattened(run).map(presence).filter { $0 != .never }
        let isOneCertain = wrapped == [.certain]
        guard case .call(let container) = place.holder else { return isOneCertain ? nil : .topLevel }
        switch treatment(of: container, file: tree.source.file, in: resolution, depth: depth) {
        case .unions:
            return nil
        case .difference:
            let before = place.before.map(presence).filter { $0 != .never }
            if before.contains(.certain) { return nil }
            if before.isEmpty, isOneCertain { return nil }
            return .firstOfDifference
        case .separates(let name):
            return isOneCertain ? nil : .separates(name)
        }
    }

    /// `statements` with each bare block replaced by its own, as OpenSCAD
    /// makes them its parent's children.
    static func flattened(_ statements: [SyntaxNode]) -> [SyntaxNode] {
        statements.flatMap { node -> [SyntaxNode] in
            node.kind == .block ? flattened(node.nodes.filter(\.isStatement)) : [node]
        }
    }

    /// Whether `statement`, in `file`, makes a child. Under `lazy-union`, a
    /// `for`, `let` or `children()` passes up as many as it makes, none
    /// included, so none is certain.
    static func presence(of statement: SyntaxNode, lazyUnion: Bool, file: SourceFileID,
                         resolution: ScopeResolution) -> Presence {
        switch statement.kind {
        case .assignment, .moduleDefinition, .functionDefinition, .emptyStatement, .useStatement, .includeStatement:
            return .never
        case .forStatement, .letStatement:
            return lazyUnion ? .maybe : .certain
        case .moduleCall:
            return lazyUnion && isAllChildren(statement, file: file, in: resolution) ? .maybe : .certain
        case .modifier:
            let isHash = statement.significantTokens.first?.kind == .symbol(.hash)
            guard isHash, let inner = statement.childStatement else { return .maybe }
            return presence(of: inner, lazyUnion: lazyUnion, file: file, resolution: resolution)
        default:
            return .maybe
        }
    }
}
