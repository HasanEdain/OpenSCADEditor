import Foundation

/// A position in source text, counted in UTF-8 bytes from the start: the
/// unit the file is stored in and the parser works in. A distinct type, so it
/// can't be mixed up with a UTF-16 offset (TextKit's unit).
nonisolated struct SourceOffset: Hashable, Comparable, Sendable {
    let utf8: Int

    static func < (lhs: SourceOffset, rhs: SourceOffset) -> Bool {
        lhs.utf8 < rhs.utf8
    }
}
