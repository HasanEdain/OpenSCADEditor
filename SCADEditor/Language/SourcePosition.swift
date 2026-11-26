import Foundation

/// A line and column, both counted from 1, as messages show them. OpenSCAD
/// reports only the line; the column counts Unicode scalars from the start of
/// the line, so `é` and `😀` are one column each.
nonisolated struct SourcePosition: Hashable, Sendable {
    let line: Int
    let column: Int
}
