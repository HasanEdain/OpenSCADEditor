import Foundation

/// One statement of a statement list after includes are spliced in: the
/// file it was written in, and the files being included around it, which an
/// `include` of one of them would repeat and so is refused.
nonisolated struct ScopedStatement {
    let node: SyntaxNode
    let source: SourceText
    let includes: [SourceFileID]
}
