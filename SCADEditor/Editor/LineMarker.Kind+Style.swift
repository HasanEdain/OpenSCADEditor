import AppKit

/// How a marker of each kind looks: its rank (most severe first), icon and
/// tint, all named system colors and symbols.
extension LineMarker.Kind {

    /// Higher is more severe; an echo, which isn't a problem, is least.
    var rank: Int {
        switch self {
        case .error: 3
        case .warning: 2
        case .deprecated: 1
        case .echo: 0
        }
    }

    var symbolName: String {
        switch self {
        case .error: "xmark.octagon.fill"
        case .warning: "exclamationmark.triangle.fill"
        case .deprecated: "clock.badge.exclamationmark"
        case .echo: "text.bubble"
        }
    }

    var tint: NSColor {
        switch self {
        case .error: .systemRed
        case .warning: .systemYellow
        case .deprecated: .systemOrange
        case .echo: .systemGray
        }
    }

    var label: String {
        switch self {
        case .error: "Error"
        case .warning: "Warning"
        case .deprecated: "Deprecated"
        case .echo: "Echo"
        }
    }
}
