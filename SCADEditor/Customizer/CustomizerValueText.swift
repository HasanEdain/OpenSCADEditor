import Foundation

/// How a control's value is written into the file: a number in its
/// shortest form (`40`, not `40.0`), a string quoted with `"` and `\`
/// escaped, a boolean as `true` or `false`.
nonisolated enum CustomizerValueText {

    /// The largest number written without a fraction or exponent.
    private static let largestPlain = 1e15
    /// The most decimal places a step is taken to have.
    private static let maximumDecimals = 10

    static func text(of value: CustomizerParameter.Value) -> String {
        switch value {
        case .number(let number): text(of: number)
        case .boolean(let flag): flag ? "true" : "false"
        case .string(let string): quoted(string)
        case .vector(let numbers): "[" + numbers.map { text(of: $0) }.joined(separator: ", ") + "]"
        }
    }

    /// A number in the shortest form that reads back as the same number.
    static func text(of number: Double) -> String {
        if number == number.rounded(), abs(number) < largestPlain { return String(Int64(number)) }
        return "\(number)"
    }

    /// `number` rounded to `step`'s decimal places, so whole steps added in
    /// floating point (0.1 three times is 0.30000000000000004) write as 0.3.
    static func rounded(_ number: Double, toStep step: Double) -> Double {
        let decimals = decimalPlaces(of: step)
        let scale = pow(10, Double(decimals))
        return (number * scale).rounded() / scale
    }

    /// How many decimal places `step` is written with: 0.25 has 2.
    private static func decimalPlaces(of step: Double) -> Int {
        let written = text(of: abs(step))
        guard !written.contains("e"), let dot = written.firstIndex(of: ".") else { return 0 }
        return min(written.distance(from: dot, to: written.endIndex) - 1, maximumDecimals)
    }

    private static func quoted(_ string: String) -> String {
        let escaped = string.replacingOccurrences(of: "\\", with: "\\\\").replacingOccurrences(of: "\"", with: "\\\"")
            .replacingOccurrences(of: "\n", with: "\\n").replacingOccurrences(of: "\t", with: "\\t")
            .replacingOccurrences(of: "\r", with: "\\r")
        return "\"" + escaped + "\""
    }
}
