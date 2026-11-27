#if DEBUG
import AppKit

/// The spike's colors for each highlight style: system colors, so they
/// follow light and dark mode. `syntax-coloring` builds the real theme.
enum EditorSpikeTheme {

    static func color(for style: HighlightStyle) -> NSColor {
        switch style {
        case .comment: .systemGreen
        case .string: .systemRed
        case .number: .systemBlue
        case .keyword: .systemPink
        case .specialVariable: .systemOrange
        case .module: .systemTeal
        case .function: .systemIndigo
        case .builtin: .systemPurple
        case .error: .systemRed
        }
    }

    /// The background of a bracket and its partner at the caret.
    static let pairBackground = NSColor.findHighlightColor

    static let font = NSFont.monospacedSystemFont(ofSize: NSFont.systemFontSize, weight: .regular)
}
#endif
