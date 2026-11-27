import AppKit

/// The column guide: where it sits, as a preference the user sets in
/// Settings (`editor.columnGuide.v1` in the app's key-value storage), and
/// how far from the text's left edge that column is. It only shows; the
/// text is never wrapped or changed to fit it (`ENGINEERING_LOCAL.md`).
enum ColumnGuide {

    static let storageKey = "editor.columnGuide.v1"
    static let defaultColumn = 80
    /// The columns Settings offers.
    static let columns = 20 ... 240
    /// The wash past the guide: a light red for now, clearly visible, until
    /// `column-guide-tuning` settles its color and strength against the
    /// coloring around it.
    static let washColor = NSColor.systemRed
    /// How strongly the wash covers what is under it.
    static let washStrength: CGFloat = 0.25

    /// The guide's x in the text view: the text's origin, the line
    /// fragment's padding, and `column` widths of a digit, the width every
    /// character has in a monospaced font.
    static func x(column: Int, font: NSFont, textOriginX: CGFloat, padding: CGFloat) -> CGFloat {
        let characterWidth = ("0" as NSString).size(withAttributes: [.font: font]).width
        return textOriginX + padding + CGFloat(column) * characterWidth
    }
}
