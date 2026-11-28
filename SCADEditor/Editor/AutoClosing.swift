import Foundation

/// What typing a bracket or a quote does, and the closing characters the
/// editor inserted (`ENGINEERING_LOCAL.md`'s one exception to never
/// inserting what the user didn't type). Typing an opener inserts its
/// closer after the caret when the next character allows, or wraps a
/// selection; typing a closer just before one the editor inserted steps
/// past it; deleting between an inserted pair removes both. Never inside a
/// string or comment. Offsets are UTF-16, as the text view's.
nonisolated struct AutoClosing: Sendable {

    /// Each opener and its closer; a quote is both.
    static let closers: [Character: Character] = ["(": ")", "[": "]", "{": "}", "\"": "\""]
    /// What may follow the caret for an opener to close: a closer, `;` or
    /// `,` (spaces and the end of the line are checked apart).
    static let closesBefore: Set<Character> = [")", "]", "}", ";", ","]

    /// What a keystroke becomes instead of the text view's own insertion.
    enum Edit: Equatable, Sendable {
        /// Replace `range` with `text`, then select `selection`.
        case replace(NSRange, with: String, selection: NSRange)
        /// Move the caret to `location`, changing nothing.
        case moveCaret(to: Int)
    }

    /// An inserted pair: the opener's offset and the closer's.
    struct Pair: Equatable, Sendable {
        let open: Int
        let close: Int
    }

    /// The pairs whose closer the editor inserted, still live.
    private(set) var inserted: [Pair] = []

    /// What typing `string` over `selection` does, or `nil` for the text
    /// view's own insertion; `inStringOrComment` is where the caret is.
    func typing(_ string: String, selection: NSRange, in text: NSString, inStringOrComment: Bool) -> Edit? {
        guard string.count == 1, let typed = string.first else { return nil }
        if selection.length == 0, let pair = inserted.last(where: { $0.close == selection.location }),
           character(at: pair.close, in: text) == typed {
            return .moveCaret(to: selection.location + 1)
        }
        guard let closer = Self.closers[typed], !inStringOrComment else { return nil }
        if selection.length > 0 {
            let inner = text.substring(with: selection)
            return .replace(selection, with: "\(typed)\(inner)\(closer)",
                            selection: NSRange(location: selection.location + 1, length: selection.length))
        }
        guard closes(before: character(at: selection.location, in: text)) else { return nil }
        return .replace(selection, with: "\(typed)\(closer)", selection: NSRange(location: selection.location + 1, length: 0))
    }

    /// What deleting `range` with the caret at `selection` does: between an
    /// inserted pair, both go.
    func deleting(_ range: NSRange, selection: NSRange, in text: NSString) -> Edit? {
        guard selection.length == 0, range.length == 1, range.location == selection.location - 1,
              inserted.contains(Pair(open: range.location, close: selection.location)) else { return nil }
        return .replace(NSRange(location: range.location, length: 2), with: "",
                        selection: NSRange(location: range.location, length: 0))
    }

    /// Records the pair an opener just inserted at `location`.
    mutating func inserted(openerAt location: Int) {
        inserted.append(Pair(open: location, close: location + 1))
    }

    /// Moves the pairs with an edit of `range` (as it was) changing the
    /// length by `delta`; a pair the edit touches is forgotten.
    mutating func textEdited(in range: NSRange, changeInLength delta: Int) {
        let oldEnd = NSMaxRange(range) - delta
        inserted = inserted.compactMap { pair in
            if pair.close < range.location { return pair }
            if pair.open >= oldEnd { return Pair(open: pair.open + delta, close: pair.close + delta) }
            // The edit is inside the pair, between its brackets: only the closer moves.
            if pair.open < range.location, pair.close >= oldEnd { return Pair(open: pair.open, close: pair.close + delta) }
            return nil
        }
    }

    /// Forgets the pairs the caret has left; a selection leaves them all.
    mutating func caretMoved(to selection: NSRange) {
        inserted.removeAll { selection.length > 0 || selection.location <= $0.open || selection.location > $0.close }
    }

    private func character(at location: Int, in text: NSString) -> Character? {
        guard location < text.length else { return nil }
        return Character(text.substring(with: text.rangeOfComposedCharacterSequence(at: location)))
    }

    private func closes(before next: Character?) -> Bool {
        guard let next else { return true }
        return next.isWhitespace || Self.closesBefore.contains(next)
    }
}
