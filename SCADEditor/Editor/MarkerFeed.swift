import Foundation

/// The markers to show and which analysis they came from: the editor
/// replaces its markers only when `generation` changes, so markers it has
/// moved with edits since aren't reset on every update.
struct MarkerFeed {
    let generation: Int
    let markers: [LineMarker]

    static let none = MarkerFeed(generation: 0, markers: [])
}
