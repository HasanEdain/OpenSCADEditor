import Foundation

/// A string literal's value, its escapes read as OpenSCAD 2026.10.31 reads
/// them (checked by running it):
///
/// - `\n`, `\t`, `\r`, `\\` and `\"`;
/// - `\xHH`, two hex digits from `01` to `7F`; `\uHHHH`, four; `\UHHHHHH`, six;
/// - an escape naming no character (`\x00`, a surrogate, past U+10FFFF) is
///   a space;
/// - any other escape, a malformed one included, drops its backslash and
///   keeps what follows (`\q` is `q`, `\x80` is `x80`). OpenSCAD warns.
nonisolated enum StringLiteral {

    /// What an escape that names no character becomes.
    static let replacement: Unicode.Scalar = " "
    private static let highestHexEscape: UInt32 = 0x7F

    /// The value of the literal `token`, quotes included; an unterminated
    /// literal has no closing quote to drop.
    static func value(of token: String) -> String {
        read(token).value
    }

    /// The value, and how many escapes in it OpenSCAD calls undefined.
    static func read(_ token: String) -> (value: String, undefinedEscapes: Int) {
        var scalars = Array(token.unicodeScalars)
        if scalars.first == "\"" { scalars.removeFirst() }
        if scalars.last == "\"", !endsInEscapedQuote(scalars) { scalars.removeLast() }
        var result = String.UnicodeScalarView()
        var undefinedEscapes = 0
        var index = 0
        while index < scalars.count {
            let scalar = scalars[index]
            index += 1
            guard scalar == "\\", index < scalars.count else {
                result.append(scalar)
                continue
            }
            let marker = scalars[index]
            index += 1
            switch marker {
            case "n": result.append("\n")
            case "t": result.append("\t")
            case "r": result.append("\r")
            case "x", "u", "U":
                let length = marker == "x" ? 2 : marker == "u" ? 4 : 6
                if let code = hex(scalars, from: index, length: length),
                   marker != "x" || code <= highestHexEscape {
                    result.append(code == 0 ? replacement : Unicode.Scalar(code) ?? replacement)
                    index += length
                } else {
                    result.append(marker)
                    undefinedEscapes += 1
                }
            case "\\", "\"": result.append(marker)
            default:
                result.append(marker)
                undefinedEscapes += 1
            }
        }
        return (String(result), undefinedEscapes)
    }

    private static func hex(_ scalars: [Unicode.Scalar], from start: Int, length: Int) -> UInt32? {
        guard start + length <= scalars.count else { return nil }
        let text = String(String.UnicodeScalarView(scalars[start ..< start + length]))
        guard text.allSatisfy(\.isHexDigit) else { return nil }
        return UInt32(text, radix: 16)
    }

    /// Whether the final quote is escaped: preceded by an odd run of `\`.
    private static func endsInEscapedQuote(_ scalars: [Unicode.Scalar]) -> Bool {
        var backslashes = 0
        var index = scalars.count - 2
        while index >= 0, scalars[index] == "\\" {
            backslashes += 1
            index -= 1
        }
        return backslashes % 2 == 1
    }
}
