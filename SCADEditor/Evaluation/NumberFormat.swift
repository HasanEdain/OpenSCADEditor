import Foundation

/// How OpenSCAD 2026.10.31 writes a number (checked by running it): six
/// significant digits, an exact half rounding up, trailing zeros dropped;
/// exponent form when the leading digit's power of ten is below -5 or 6 and
/// above, as `1e-6`, `1.23457e+6`; `inf`, `-inf` and `nan`; `-0` as `0`.
nonisolated enum NumberFormat {

    static let significantDigits = 6
    /// The lowest power of ten written without an exponent (`0.00001`).
    static let lowestFixedExponent = -5
    /// Enough digits that what follows the sixth decides its rounding
    /// exactly: a double's exact decimal value has run out, or a nonzero
    /// digit has shown, long before this.
    private static let exactDigits = 40

    static func string(_ value: Double) -> String {
        if value.isNaN { return "nan" }
        if value.isInfinite { return value < 0 ? "-inf" : "inf" }
        if value == 0 { return "0" }
        var (digits, exponent) = rounded(abs(value))
        let sign = value < 0 ? "-" : ""
        while digits.count > 1, digits.last == "0" { digits.removeLast() }
        if exponent < lowestFixedExponent || exponent >= significantDigits {
            let mantissa = digits.count > 1 ? "\(digits.first ?? "0").\(digits.dropFirst())" : digits
            return "\(sign)\(mantissa)e\(exponent < 0 ? "-" : "+")\(abs(exponent))"
        }
        if exponent < 0 {
            return sign + "0." + String(repeating: "0", count: -exponent - 1) + digits
        }
        let whole = exponent + 1
        if digits.count <= whole {
            return sign + digits + String(repeating: "0", count: whole - digits.count)
        }
        return sign + digits.prefix(whole) + "." + digits.dropFirst(whole)
    }

    /// The six significant digits of `magnitude`, rounded half up on its
    /// exact value, and the power of ten of the first.
    private static func rounded(_ magnitude: Double) -> (digits: String, exponent: Int) {
        let exact = String(format: "%.\(exactDigits)e", magnitude)
        let parts = exact.split(separator: "e")
        guard parts.count == 2, var exponent = Int(parts[1]) else { return (exact, 0) }
        let all = parts[0].filter(\.isNumber).compactMap(\.wholeNumberValue)
        var kept = Array(all.prefix(significantDigits))
        if all.count > significantDigits, all[significantDigits] >= 5 {
            var index = kept.count - 1
            while index >= 0 {
                kept[index] += 1
                if kept[index] < 10 { break }
                kept[index] = 0
                index -= 1
            }
            if index < 0 {
                kept.insert(1, at: 0)
                kept.removeLast()
                exponent += 1
            }
        }
        return (kept.map(String.init).joined(), exponent)
    }
}
