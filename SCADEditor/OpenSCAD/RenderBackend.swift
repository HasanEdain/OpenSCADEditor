import Foundation

/// The geometry backend OpenSCAD renders with, passed as `--backend=`.
nonisolated enum RenderBackend: String, CaseIterable, Sendable {
    case manifold
    case cgal
}
