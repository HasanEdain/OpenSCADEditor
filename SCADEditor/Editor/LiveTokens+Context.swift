import Foundation

nonisolated extension LiveTokens {

    /// Whether `offset` (UTF-8) is inside a string or a comment: after its
    /// opening and before its end (a line comment, or anything that runs to
    /// the end of the file, includes its end).
    func isInStringOrComment(at offset: Int) -> Bool {
        guard let token = tokens(overlapping: max(0, offset - 1) ..< offset).last else { return false }
        let start = token.range.start.utf8, end = token.range.end.utf8
        switch token.kind {
        case .string, .blockComment: return start < offset && offset < end
        case .lineComment, .unterminatedString, .unterminatedComment: return start < offset && offset <= end
        default: return false
        }
    }
}
