import AppKit
import os

/// How the editor's text looks: font family, size, weight and slant, and
/// its colors. Defined here, never in the text view, and replaceable while
/// the app runs (`EditorAppearance`). Colors are system colors, so they
/// follow light and dark mode.
struct EditorStyle: Equatable {

    private static let logger = Logger(subsystem: "com.npcdevelopment.scadeditor", category: "editor")

    /// The font family; `nil` for the system's monospaced font.
    var family: String?
    var size: CGFloat
    var weight: NSFont.Weight
    var isItalic: Bool
    var textColor: NSColor
    var backgroundColor: NSColor
    var insertionPointColor: NSColor

    static let standard = EditorStyle(
        family: nil, size: NSFont.systemFontSize, weight: .regular, isItalic: false,
        textColor: .textColor, backgroundColor: .textBackgroundColor, insertionPointColor: .textColor)

    /// The font this style names; the system's monospaced font at the same
    /// size and weight when the family isn't installed.
    var font: NSFont {
        var base = NSFont.monospacedSystemFont(ofSize: size, weight: weight)
        if let family {
            if let named = NSFontManager.shared.font(withFamily: family, traits: [],
                                                     weight: Self.fontManagerWeight(weight), size: size) {
                base = named
            } else {
                Self.logger.notice("font family \(family, privacy: .public) isn't installed; using the system's monospaced font")
            }
        }
        guard isItalic else { return base }
        return NSFontManager.shared.convert(base, toHaveTrait: .italicFontMask)
    }

    /// `NSFontManager`'s weight scale (0–15, 5 regular, 9 bold) for a
    /// font weight (-1…1, 0 regular).
    private static func fontManagerWeight(_ weight: NSFont.Weight) -> Int {
        let regular = 5.0, steps = 5.0
        return Int((regular + Double(weight.rawValue) * steps).rounded())
    }
}
