import AppKit
import os

/// How each kind of source looks: the standard theme's named colors in the
/// asset catalog (`Syntax/…`, with light and dark values), with any color
/// the user chose in Settings in their place (`ThemeOverrides`), and,
/// where color alone can't carry it (a reader who can't tell red from
/// green), a cue the text system draws rather than sets: an error token's
/// dotted underline, beside the string's equally red, kept whatever color
/// is chosen. Every style keeps the editor's one font, so no cue changes a
/// glyph's width or a line's height. Comments and strings carry their own
/// marks (`//`, quotes); keywords are known words.
nonisolated struct SyntaxTheme: Equatable {

    /// WCAG AA for text: a chosen color below it is warned about.
    static let minimumContrast = 4.5

    private static let logger = Logger(subsystem: "com.npcdevelopment.scadeditor", category: "editor")

    static let standard = SyntaxTheme()

    let overrides: ThemeOverrides
    /// Each slot's color, made once: the catalog's own while not
    /// overridden, else one that gives each appearance its color.
    private let colors: [ColorSlot: NSColor]

    init(overrides: ThemeOverrides = ThemeOverrides()) {
        self.overrides = overrides
        var colors: [ColorSlot: NSColor] = [:]
        for slot in ColorSlot.allCases {
            let standard = Self.color(named: slot.assetName)
            let light = overrides[slot, .light], dark = overrides[slot, .dark]
            guard light != nil || dark != nil else {
                colors[slot] = standard
                continue
            }
            let lightColor = light?.nsColor ?? ThemeAppearance.light.resolve(standard)?.nsColor ?? standard
            let darkColor = dark?.nsColor ?? ThemeAppearance.dark.resolve(standard)?.nsColor ?? standard
            colors[slot] = NSColor(name: nil) { ThemeAppearance($0) == .dark ? darkColor : lightColor }
        }
        self.colors = colors
    }

    static func == (lhs: SyntaxTheme, rhs: SyntaxTheme) -> Bool { lhs.overrides == rhs.overrides }

    /// The named color, or the text color (logged) if the catalog lacks it.
    static func color(named name: String) -> NSColor {
        if let color = NSColor(named: name) { return color }
        logger.error("the asset catalog has no color \(name, privacy: .public); using the text color")
        return .textColor
    }

    func color(ofSlot slot: ColorSlot) -> NSColor { colors[slot] ?? Self.color(named: slot.assetName) }

    func color(for style: HighlightStyle) -> NSColor { color(ofSlot: ColorSlot(style)) }

    /// The background of the bracket pair at the caret.
    var bracketPairBackground: NSColor { color(ofSlot: .bracketPair) }

    /// The slot's color as it looks in `appearance`.
    func srgb(for slot: ColorSlot, in appearance: ThemeAppearance) -> SRGBColor? {
        overrides[slot, appearance] ?? appearance.resolve(Self.color(named: slot.assetName))
    }

    /// How readable the slot is in `appearance`: a text color against the
    /// editor's background, the bracket pair's background under plain text.
    func contrast(for slot: ColorSlot, in appearance: ThemeAppearance) -> Double? {
        let other = slot.isBackground ? NSColor.textColor : NSColor.textBackgroundColor
        guard let color = srgb(for: slot, in: appearance), let against = appearance.resolve(other) else { return nil }
        return color.contrast(with: against)
    }

    /// Whether the style is underlined, its cue besides color.
    static func isUnderlined(_ style: HighlightStyle) -> Bool { style == .error }

    /// The display attributes for `style` over text in `font`, which every
    /// style keeps; plain text's for `nil`.
    func attributes(for style: HighlightStyle?, font: NSFont, textColor: NSColor) -> [NSAttributedString.Key: Any] {
        guard let style else { return [.foregroundColor: textColor, .font: font] }
        var attributes: [NSAttributedString.Key: Any] = [.foregroundColor: color(for: style), .font: font]
        if Self.isUnderlined(style) {
            attributes[.underlineStyle] = NSUnderlineStyle.single.union(.patternDot).rawValue
        }
        return attributes
    }
}
