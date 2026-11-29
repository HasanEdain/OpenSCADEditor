import AppKit

/// How a marker of each kind looks: its rank (most severe first), icon and
/// tint, all named system colors and symbols.
extension LineMarker.Kind {

    /// Higher is more severe; the editor's own note, below every message
    /// OpenSCAD gives; an echo, which isn't a problem, less, and a fold,
    /// which says nothing about the code, least.
    var rank: Int {
        switch self {
        case .error: 4
        case .warning: 3
        case .deprecated: 2
        case .note: 1
        case .echo: 0
        case .folded: -1
        }
    }

    var symbolName: String {
        switch self {
        case .error: "xmark.octagon.fill"
        case .warning: "exclamationmark.triangle.fill"
        case .deprecated: "clock.badge.exclamationmark"
        case .note: "info.circle"
        case .echo: "text.bubble"
        case .folded: "ellipsis"
        }
    }

    var tint: NSColor {
        switch self {
        case .error: .systemRed
        case .warning: .systemYellow
        case .deprecated: .systemOrange
        case .note: .systemTeal
        case .echo: .systemGray
        case .folded: .secondaryLabelColor
        }
    }

    var label: String {
        switch self {
        case .error: "Error"
        case .warning: "Warning"
        case .deprecated: "Deprecated"
        case .note: "Note"
        case .echo: "Echo"
        case .folded: "Folded"
        }
    }
}
