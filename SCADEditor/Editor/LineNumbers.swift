import AppKit

/// The gutter's line numbers: on unless turned off in Settings, in the
/// editor's font a little smaller, with digits all one width, right-aligned
/// in a column as wide as the file's last line number.
nonisolated enum LineNumbers {

    /// Whether they are shown, in the app's key-value storage.
    static let storageKey = "editor.lineNumbers.shown.v1"
    static let shownByDefault = true

    /// Their size against the editor font's.
    static let fontScale: CGFloat = 0.85
    /// Space either side of the column, in points.
    static let padding: CGFloat = 4

    /// The editor's font at `fontScale`, its digits all one width.
    static func font(for editorFont: NSFont) -> NSFont {
        let descriptor = editorFont.fontDescriptor.addingAttributes([
            .featureSettings: [[NSFontDescriptor.FeatureKey.typeIdentifier: kNumberSpacingType,
                                NSFontDescriptor.FeatureKey.selectorIdentifier: kMonospacedNumbersSelector]],
        ])
        let size = editorFont.pointSize * fontScale
        return NSFont(descriptor: descriptor, size: size) ?? NSFont.monospacedDigitSystemFont(ofSize: size, weight: .regular)
    }

    /// How many digits `number` has; 1 for anything below 10.
    static func digits(of number: Int) -> Int {
        var digits = 1, rest = number.magnitude
        while rest >= 10 {
            rest /= 10
            digits += 1
        }
        return digits
    }

    /// The column's width for a file of `lineCount` lines, padded; 0 when hidden.
    static func columnWidth(lineCount: Int, font: NSFont, shown: Bool) -> CGFloat {
        guard shown else { return 0 }
        let digit = ("0" as NSString).size(withAttributes: [.font: font]).width
        return ceil(digit * CGFloat(digits(of: lineCount))) + 2 * padding
    }
}
