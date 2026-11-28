import Foundation

/// What changed between two texts, as one span in UTF-8 offsets: the bytes
/// they share at the start and at the end are untouched, and everything
/// between was replaced. Several edits between the two read as one span
/// covering them all.
nonisolated struct TextEdit: Equatable, Sendable {

    /// Where the change starts, in both texts.
    let start: Int
    /// Where it ends in the old text, and in the new.
    let oldEnd: Int
    let newEnd: Int

    var delta: Int { newEnd - oldEnd }
    /// Whether the texts differ at all.
    var changes: Bool { start != oldEnd || start != newEnd }

    init(from old: [UInt8], to new: [UInt8]) {
        let shorter = min(old.count, new.count)
        var prefix = 0
        while prefix < shorter, old[prefix] == new[prefix] { prefix += 1 }
        var suffix = 0
        while suffix < shorter - prefix, old[old.count - 1 - suffix] == new[new.count - 1 - suffix] { suffix += 1 }
        start = prefix
        oldEnd = old.count - suffix
        newEnd = new.count - suffix
    }
}
