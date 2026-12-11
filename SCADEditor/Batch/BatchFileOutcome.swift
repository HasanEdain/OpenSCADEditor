import Foundation

/// How one file of a batch ended.
nonisolated enum BatchFileOutcome: Equatable, Sendable {
    /// Written into the output folder, replacing any file of its name.
    case written
    /// Not written; `reason` is OpenSCAD's own message where it gave one.
    case failed(reason: String)
    /// Stopped before it was written.
    case stopped
}
