import AppKit
import os

/// How each kind of source looks: a named color from the asset catalog
/// (`Syntax/…`, with light and dark values), and, where color alone can't
/// carry it (a reader who can't tell red from green), a cue the text system
/// draws rather than sets: an error token's dotted underline, beside the
/// string's equally red. Every style keeps the editor's one font, so no cue
/// changes a glyph's width or a line's height. Comments and strings carry
/// their own marks (`//`, quotes); keywords are known words.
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

    /// Whether the style is underlined, its cue besides color.
    static func isUnderlined(_ style: HighlightStyle) -> Bool { style == .error }

    /// The display attributes for `style` over text in `font`, which every
    /// style keeps; plain text's for `nil`.
    static func attributes(for style: HighlightStyle?, font: NSFont,
                           textColor: NSColor) -> [NSAttributedString.Key: Any] {
        guard let style else { return [.foregroundColor: textColor, .font: font] }
        var attributes: [NSAttributedString.Key: Any] = [.foregroundColor: color(for: style), .font: font]
        if isUnderlined(style) {
            attributes[.underlineStyle] = NSUnderlineStyle.single.union(.patternDot).rawValue
        }
        return attributes
    }
}
