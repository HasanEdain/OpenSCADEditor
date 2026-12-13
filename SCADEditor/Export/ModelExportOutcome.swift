import Foundation

/// How an Export STL ended: what its status line says.
nonisolated enum ModelExportOutcome: Equatable, Sendable {
    /// Written to `fileName`, OpenSCAD having taken `duration`.
    case exported(fileName: String, duration: Duration)
    /// OpenSCAD's own reason where it gave one, or why the file couldn't be placed.
    case failed(reason: String)
    case stopped

    var summary: String {
        switch self {
        case .exported(let fileName, let duration): "Exported \(fileName) in \(RenderOutcome.seconds(duration))"
        case .failed(let reason): "Export failed: \(reason)"
        case .stopped: "Export stopped"
        }
    }

    var isFailure: Bool {
        if case .failed = self { return true }
        return false
    }
}
