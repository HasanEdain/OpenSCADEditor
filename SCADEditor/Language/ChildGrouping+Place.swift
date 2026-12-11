import Foundation

/// Where a run of statements sits, as OpenSCAD 2026.10.31 makes children
/// (measured on its `.csg`). Stock, a bare block's statements are its
/// parent's children, and anything else (`for`, `if`, `let`, `echo`,
/// `assert`, a modifier, a definition, the file) groups what it holds, so
/// grouping inside it changes nothing. Under `lazy-union`, `for`, `if` and
/// `else`, `let`, `echo`, `assert` and `#` pass their children up too; `!`
/// makes them the top level, and the top level is no longer unioned: each of
/// its children is an object of its own in the mesh OpenSCAD writes.
nonisolated extension ChildGrouping {

    static let lazyUnionFeature = "lazy-union"

    /// A run's place: whose children it is among, and what comes before it there.
    struct Place {
        enum Holder {
            /// The module call whose children the run is among.
            case call(SyntaxNode)
            /// The file's own children, each its own object (`lazy-union`).
            case topLevel
        }

        let holder: Holder
        /// The statements before the run among the holder's children: the
        /// earlier siblings in each block on the way down, flattened. A
        /// statement under a `for` comes after those before it in the body
        /// in every pass.
        let before: [SyntaxNode]
    }

    /// The place of `statement`, under `root`; `nil` where grouping it can't
    /// change the model.
    static func place(of statement: SyntaxNode, in root: SyntaxNode, lazyUnion: Bool) -> Place? {
        guard let path = root.ancestors(of: statement) else { return nil }
        var before: [SyntaxNode] = [], below = statement
        for parent in path.reversed() {
            switch parent.kind {
            case .moduleCall:
                return Place(holder: .call(parent), before: flattened(before))
            case .block:
                before += parent.nodes.filter { $0.isStatement && $0.range.end <= below.range.start }
            case .sourceFile:
                return lazyUnion ? Place(holder: .topLevel, before: flattened(before)) : nil
            case .forStatement, .letStatement, .ifStatement, .elseClause, .echoStatement, .assertStatement:
                guard lazyUnion else { return nil }
            case .modifier:
                guard lazyUnion else { return nil }
                switch parent.significantTokens.first?.kind {
                case .symbol(.hash): break
                case .symbol(.bang): return Place(holder: .topLevel, before: [])
                default: return nil  // `%` and `*` keep what they hold out of the model.
                }
            default:
                return nil
            }
            below = parent
        }
        return nil
    }

    /// Whether `call` is OpenSCAD's own `children()` with no index, which
    /// under `lazy-union` passes up every child the module was given.
    static func isAllChildren(_ call: SyntaxNode, file: SourceFileID, in resolution: ScopeResolution) -> Bool {
        guard call.kind == .moduleCall, let callee = call.callee,
              resolution.uses.contains(where: {
                  $0.namespace == .module && $0.location == FileRange(file: file, range: callee.range)
                      && $0.name == BuiltinNames.childrenModule && $0.resolution == .unresolved
              }) else { return false }
        let arguments = call.nodes.first { $0.kind == .argumentList }
        return !(arguments?.nodes.contains { $0.kind == .argument } ?? false)
    }
}
