import Foundation

nonisolated extension Value {

    /// The value written as OpenSCAD source that reads back as exactly it,
    /// for a parameter's default (`ExtractPlan`): numbers in full (`6`,
    /// `0.3333333333333333`), unlike echo's six digits. `nil` for what has no
    /// such literal: `undef`, `inf`, `nan`, a range, a function or an object.
    var literalText: String? {
        switch self {
        case .bool(let value): value ? "true" : "false"
        case .number(let value): Self.numberText(value)
        case .string(let value): "\"" + Self.escaped(value) + "\""
        case .vector(let elements):
            elements.map(\.literalText).reduce("[" as String?) { text, element in
                guard let text, let element else { return nil }
                return text == "[" ? text + element : text + ", " + element
            }.map { $0 + "]" }
        case .undef, .range, .function, .object: nil
        }
    }

    /// Whole numbers without a fraction; others as Swift's shortest text that
    /// reads back as the same double, which OpenSCAD reads too.
    private static func numberText(_ value: Double) -> String? {
        guard value.isFinite else { return nil }
        if value == value.rounded(), abs(value) < wholeNumberLimit { return String(Int64(value)) }
        return "\(value)"
    }

    /// Beyond this a whole number is written in Swift's exponent form.
    private static let wholeNumberLimit = 1e15

    private static func escaped(_ text: String) -> String {
        text.reduce(into: "") { result, character in
            switch character {
            case "\\": result += "\\\\"
            case "\"": result += "\\\""
            case "\n": result += "\\n"
            case "\t": result += "\\t"
            case "\r": result += "\\r"
            default: result.append(character)
            }
        }
    }
}
