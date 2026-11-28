import AppKit

/// One line height for every face the editor shows (regular, and the bold,
/// italic and bold italic a style's cue may use), so a bold keyword or an
/// italic comment never makes its line taller than the others. Faces aren't
/// raised to the middle: a baseline offset makes the text system grow the
/// line past its height. Off center by at most half the difference between
/// faces (0 for every installed monospaced family; about 0.4 pt for
/// Helvetica Neue, whose bold is taller).
extension EditorStyle {

    /// The faces a line can hold: this style's font and its cue variants.
    var faces: [NSFont] {
        let manager = NSFontManager.shared
        let regular = font
        let bold = manager.convert(regular, toHaveTrait: .boldFontMask)
        return [regular, bold, manager.convert(regular, toHaveTrait: .italicFontMask),
                manager.convert(bold, toHaveTrait: .italicFontMask)]
    }

    /// The tallest face's height, rounded up to a whole point.
    var lineHeight: CGFloat {
        faces.map(Self.height(of:)).max()?.rounded(.up) ?? Self.height(of: font).rounded(.up)
    }

    /// A face's own line height: ascender to descender, and its leading.
    static func height(of font: NSFont) -> CGFloat {
        font.ascender - font.descender + font.leading
    }

    /// Every line exactly `lineHeight` tall, with `spacing` under it (a
    /// marker's row).
    func paragraphStyle(spacing: CGFloat = 0) -> NSParagraphStyle {
        let style = NSMutableParagraphStyle()
        style.minimumLineHeight = lineHeight
        style.maximumLineHeight = lineHeight
        style.paragraphSpacing = spacing
        return style
    }
}
