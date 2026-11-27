import AppKit

/// How a marker of each severity looks: its rank (most severe first), icon
/// and tint, all named system colors and symbols.
extension Diagnostic.Severity {

    /// Higher is more severe.
    var rank: Int {
        switch self {
        case .error: 2
        case .warning: 1
        case .deprecated: 0
        }
    }

    var symbolName: String {
        switch self {
        case .error: "xmark.octagon.fill"
        case .warning: "exclamationmark.triangle.fill"
        case .deprecated: "clock.badge.exclamationmark"
        }
    }

    var tint: NSColor {
        switch self {
        case .error: .systemRed
        case .warning: .systemYellow
        case .deprecated: .systemOrange
        }
    }

    var label: String {
        switch self {
        case .error: "Error"
        case .warning: "Warning"
        case .deprecated: "Deprecated"
        }
    }
}
