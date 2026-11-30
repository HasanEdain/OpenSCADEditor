import AppKit

/// Where tabs end: a stop every `width` columns, a column being a digit's
/// width in the editor's monospaced font, without end. A preference set in
/// Settings (the app's key-value storage). AppKit's default puts 12 stops
/// 28 pt apart, 3.48 columns in the editor font, and none past the 12th, so
/// a tab ended between columns and the dimming past the guide disagreed with
/// its line (`tab-width-setting`).
nonisolated enum TabStops {

    static let storageKey = "editor.tabWidth.v1"
    static let defaultWidth = 4
    /// The widths Settings offers, in columns.
    static let widths = Array(1 ... 10)

    /// The editor's paragraph style for `width` columns in `font`: no fixed
    /// stops, one every `width` digit widths.
    static func paragraphStyle(width: Int, font: NSFont) -> NSParagraphStyle {
        let style = NSMutableParagraphStyle()
        style.tabStops = []
        style.defaultTabInterval = CGFloat(width) * ColumnGuide.characterWidth(of: font)
        return style
    }

    /// The column after `character` (UTF-16) when it starts at `column`: a
    /// tab reaches the next stop, anything else takes one column.
    static func column(after character: unichar, at column: Int, width: Int) -> Int {
        character == tab ? (column / width + 1) * width : column + 1
    }

    private static let tab = unichar(UInt8(ascii: "\t"))
}
