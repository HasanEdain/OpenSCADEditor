import AppKit

/// The column guide: where it sits and how dim the letters past it are, as
/// preferences the user sets in Settings (the app's key-value storage), how
/// far from the text's left edge that column is, and which characters lie
/// past it. It only shows; the text is never wrapped or changed to fit it
/// (`ENGINEERING_LOCAL.md`).
enum ColumnGuide {

    static let storageKey = "editor.columnGuide.v1"
    static let defaultColumn = 80
    /// The columns Settings offers.
    static let columns = 20 ... 240
    /// How opaque the letters past the guide are, a preference set in
    /// Settings: 1 is not dimmed at all, which turns the dimming off.
    static let dimStorageKey = "editor.columnGuide.dim.v1"
    static let defaultDim = 0.5
    /// The strengths Settings offers, and its step.
    static let dims = 0.2 ... 1.0
    static let dimStep = 0.05

    /// The guide's x in the text view: the text's origin, the line
    /// fragment's padding, and `column` widths of a digit, the width every
    /// character has in a monospaced font.
    static func x(column: Int, font: NSFont, textOriginX: CGFloat, padding: CGFloat) -> CGFloat {
        textOriginX + padding + CGFloat(column) * characterWidth(of: font)
    }

    /// A column's width: a digit's, the width every character has in a monospaced font.
    nonisolated static func characterWidth(of font: NSFont) -> CGFloat {
        ("0" as NSString).size(withAttributes: [.font: font]).width
    }

    /// The characters of the lines in `lines` (UTF-16) from the first that
    /// starts at or past `column`, to each line's end, its line break left
    /// out. A column counts from the line's start, a wrapped row's included:
    /// one per character, a tab to its next stop (`TabStops`), as the text
    /// is laid out, so the dimming starts where the guide's line is drawn.
    static func pastGuide(in text: NSString, lines: NSRange, column: Int,
                          tabWidth: Int = TabStops.defaultWidth) -> [NSRange] {
        var ranges: [NSRange] = []
        text.enumerateSubstrings(in: lines, options: [.byLines, .substringNotRequired]) { _, line, _, _ in
            var at = 0
            for index in line.location ..< NSMaxRange(line) {
                if at >= column {
                    ranges.append(NSRange(location: index, length: NSMaxRange(line) - index))
                    return
                }
                at = TabStops.column(after: text.character(at: index), at: at, width: tabWidth)
            }
        }
        return ranges
    }
}
