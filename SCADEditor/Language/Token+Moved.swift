import Foundation

nonisolated extension Token {

    /// The same token, `delta` bytes later (earlier if negative).
    func moved(by delta: Int) -> Token {
        guard delta != 0, let range = SourceRange(start: SourceOffset(utf8: range.start.utf8 + delta),
                                                  end: SourceOffset(utf8: range.end.utf8 + delta)) else { return self }
        return Token(kind: kind, range: range)
    }
}
