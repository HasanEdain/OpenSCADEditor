import Foundation

/// Where a control's change falls in the user's action: one whole action
/// (a choice, a click, an entry), a step of a drag, or a drag's end.
/// A drag is written as it moves and undone as one step (`customizer-edit`).
nonisolated enum CustomizerPhase: Equatable, Sendable {
    case whole
    case dragging
    case dragEnded
}
