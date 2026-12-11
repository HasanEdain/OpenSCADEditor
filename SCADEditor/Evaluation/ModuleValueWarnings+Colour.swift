import Foundation

/// `color`: a name or `#` code it can't parse, then each of a vector's
/// first four numbers out of range, then `alpha`. A number is checked as a
/// 32-bit float and written with one decimal, as OpenSCAD 2026.10.31 does,
/// so `1 + 1e-9` is in range and `123456789` is written `123456792.0`;
/// `nan` is never out of range. Anything else is ignored without a word.
nonisolated extension ModuleValueWarnings {

    /// The colour components a vector gives; any past them are ignored.
    static let colourComponents = 4
    /// The digits a `#` code may have: RGB, RGBA, RRGGBB, RRGGBBAA.
    static let hexCodeLengths: Set<Int> = [3, 4, 6, 8]

    static func colour(c: Value, alpha: Value) -> [String] {
        var warnings: [String] = []
        switch c {
        case .string(let text) where !parsesAsColour(text):
            warnings.append("Unable to parse color \"\(text)\"")
        case .vector(let elements):
            for number in elements.prefix(colourComponents).compactMap(\.number) {
                if let shown = outOfRange(number) {
                    warnings.append("color() expects numbers between 0.0 and 1.0. Value of \(shown) is out of range")
                }
            }
        default: break
        }
        if let number = alpha.number, let shown = outOfRange(number) {
            warnings.append("color() expects alpha between 0.0 and 1.0. Value of \(shown) is out of range")
        }
        return warnings
    }

    /// A CSS name in any case, or `#` and a code's hex digits.
    static func parsesAsColour(_ text: String) -> Bool {
        guard text.hasPrefix("#") else { return CSSColourNames.all.contains(text.lowercased()) }
        let digits = text.dropFirst()
        return hexCodeLengths.contains(digits.count) && digits.allSatisfy { $0.isASCII && $0.isHexDigit }
    }

    /// The number as OpenSCAD writes it when it is outside 0 to 1 as a
    /// 32-bit float; `nil` when it is in range.
    private static func outOfRange(_ number: Double) -> String? {
        let single = Float(number)
        guard single < 0 || single > 1 else { return nil }
        return String(format: "%.1f", Double(single))
    }
}
