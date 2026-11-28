import Foundation

/// The markers to show, which analysis they came from, and what settling
/// them against the caret needs (`MarkerSettling`): the editor replaces its
/// markers only when `generation` changes, so markers it has moved with
/// edits since aren't reset on every update.
struct MarkerFeed {
    let generation: Int
    let markers: [LineMarker]
    var settling: MarkerSettling.Context = .none

    static let none = MarkerFeed(generation: 0, markers: [])
}
