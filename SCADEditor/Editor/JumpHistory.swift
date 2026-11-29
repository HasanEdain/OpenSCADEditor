import Foundation

/// Where jumps to definitions left from, newest last, for Go Back: view
/// state, never saved. Each place moves with the edits made since, as the
/// text now is (UTF-16).
nonisolated struct JumpHistory: Equatable, Sendable {

    private(set) var places: [NSRange] = []

    /// The most it keeps; older places are forgotten.
    static let limit = 50

    mutating func push(_ place: NSRange) {
        places.append(place)
        if places.count > Self.limit { places.removeFirst(places.count - Self.limit) }
    }

    mutating func pop() -> NSRange? {
        places.popLast()
    }

    /// Moves the places with an edit of `range` (as it is now) that changed
    /// the length by `delta`: those after it move, one inside it goes to its start.
    mutating func textEdited(in range: NSRange, changeInLength delta: Int) {
        let oldEnd = NSMaxRange(range) - delta
        places = places.map { place in
            if NSMaxRange(place) <= range.location { return place }
            if place.location >= oldEnd { return NSRange(location: place.location + delta, length: place.length) }
            return NSRange(location: range.location, length: 0)
        }
    }
}
