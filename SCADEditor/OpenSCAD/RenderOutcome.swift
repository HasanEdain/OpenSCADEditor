import Foundation
import MeshViewKit

/// How a render ended: what the status line under the editor says.
nonisolated enum RenderOutcome: Equatable, Sendable {
    /// The model's mesh, read from OpenSCAD's STL, made in `duration`.
    case rendered(mesh: MeshV1, duration: Duration)
    /// OpenSCAD ran, but the model makes no geometry.
    case empty(duration: Duration)
    /// It failed; `reason` is OpenSCAD's own message where it gave one.
    case failed(reason: String)
    /// Stopped before it finished.
    case stopped

    /// The status line's text.
    var summary: String {
        switch self {
        case .rendered(_, let duration): "Rendered in \(Self.seconds(duration))"
        case .empty(let duration): "Rendered in \(Self.seconds(duration)): the model is empty"
        case .failed(let reason): "Render failed: \(reason)"
        case .stopped: "Render stopped"
        }
    }

    var isFailure: Bool {
        if case .failed = self { return true }
        return false
    }

    private static func seconds(_ duration: Duration) -> String {
        duration.formatted(.units(allowed: [.seconds], fractionalPart: .show(length: 1)))
    }
}
