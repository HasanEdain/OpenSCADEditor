import AppKit

/// Light or dark: each theme color has a value for both. Its raw value is
/// what the saved overrides store, so a case is never renamed.
nonisolated enum ThemeAppearance: String, CaseIterable, Codable, Sendable {
    case light
    case dark

    /// Which of the two an appearance is closest to (a high-contrast
    /// appearance counts as its light or dark base).
    init(_ appearance: NSAppearance) {
        self = appearance.bestMatch(from: [.aqua, .darkAqua]) == .darkAqua ? .dark : .light
    }

    var name: NSAppearance.Name {
        switch self {
        case .light: .aqua
        case .dark: .darkAqua
        }
    }

    /// The name Settings shows.
    var title: String {
        switch self {
        case .light: "Light"
        case .dark: "Dark"
        }
    }

    /// `color` as it looks in this appearance, in sRGB; `nil` if it has no
    /// sRGB form (a pattern).
    func resolve(_ color: NSColor) -> SRGBColor? {
        var resolved: SRGBColor?
        NSAppearance(named: name)?.performAsCurrentDrawingAppearance {
            resolved = SRGBColor(color)
        }
        return resolved
    }
}
