import Foundation

/// The built-ins on strings and characters.
nonisolated extension BuiltinFunctions {

    static let text: [String: (BuiltinCall) -> Value] = [
        "str": { .string($0.arguments.map(\.text).joined()) },
        "chr": { .string($0.arguments.map(characters).joined()) },
        "ord": ord,
    ]

    /// A number's character (its integer part, U+0001 to U+10FFFF, not a
    /// surrogate), a vector's characters in order, and nothing for anything else.
    private static func characters(_ value: Value) -> String {
        switch value {
        case .number(let number):
            guard let code = Value.integer(number), code > 0, let small = UInt32(exactly: code),
                  let scalar = Unicode.Scalar(small) else { return "" }
            return String(scalar)
        case .vector(let elements):
            return elements.map(characters).joined()
        default:
            return ""
        }
    }

    /// The code point of a string's first character.
    private static func ord(_ call: BuiltinCall) -> Value {
        guard call.expect(1), let text = call.string(0), let first = text.unicodeScalars.first else { return .undef }
        return .number(Double(first.value))
    }
}
