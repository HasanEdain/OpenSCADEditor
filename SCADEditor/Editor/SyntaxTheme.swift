import AppKit
import os

/// How each kind of source looks: a named color from the asset catalog
/// (`Syntax/…`, with light and dark values), and a cue besides color for
/// what color alone can't carry (a reader who can't tell red from green):
/// keywords bold, comments italic, an error token bold with a dotted
/// underline. The cues change no glyph's width or line's height, so the
/// text stays on its monospaced grid.
nonisolated enum SyntaxTheme {

    private static let logger = Logger(subsystem: "com.npcdevelopment.scadeditor", category: "editor")

    /// The asset catalog's name for each style's color.
    static func colorName(for style: HighlightStyle) -> String {
        switch style {
        case .comment: "Syntax/Comment"
        case .string: "Syntax/String"
        case .number: "Syntax/Number"
        case .keyword: "Syntax/Keyword"
        case .specialVariable: "Syntax/SpecialVariable"
        case .module: "Syntax/Module"
        case .function: "Syntax/Function"
        case .builtin: "Syntax/Builtin"
        case .error: "Syntax/Error"
        }
    }

    /// The background of the bracket pair at the caret.
    static let bracketPairColorName = "Syntax/BracketPair"

    /// The named color, or the text color (logged) if the catalog lacks it.
    static func color(named name: String) -> NSColor {
        if let color = NSColor(named: name) { return color }
        logger.error("the asset catalog has no color \(name, privacy: .public); using the text color")
        return .textColor
    }

    static func color(for style: HighlightStyle) -> NSColor { color(named: colorName(for: style)) }

    static var bracketPairBackground: NSColor { color(named: bracketPairColorName) }

    /// The font traits each style adds to the editor's font.
    static func traits(for style: HighlightStyle) -> NSFontTraitMask {
        switch style {
        case .keyword, .error: .boldFontMask
        case .comment: .italicFontMask
        default: []
        }
    }

    /// Whether the style is underlined, its cue besides color and weight.
    static func isUnderlined(_ style: HighlightStyle) -> Bool { style == .error }

    /// The display attributes for `style` in the editor's `editor` style;
    /// plain text's for `nil`. Every line has one height, holding each face
    /// (`EditorStyle+LineHeight`).
    static func attributes(for style: HighlightStyle?, in editor: EditorStyle) -> [NSAttributedString.Key: Any] {
        let traits = style.map(traits(for:)) ?? []
        let face = traits.isEmpty ? editor.font : NSFontManager.shared.convert(editor.font, toHaveTrait: traits)
        var attributes: [NSAttributedString.Key: Any] = [
            .foregroundColor: style.map(color(for:)) ?? editor.textColor,
            .font: face,
        ]
        if let style, isUnderlined(style) {
            attributes[.underlineStyle] = NSUnderlineStyle.single.union(.patternDot).rawValue
        }
        return attributes
    }
}
