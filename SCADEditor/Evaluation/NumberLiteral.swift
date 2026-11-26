import Foundation

/// A number literal's value: decimal (`1`, `1.`, `.5`, `1e3`) or
/// hexadecimal (`0xFF`), as the lexer matches them.
nonisolated enum NumberLiteral {

    private static let hexPrefix = "0x"

    static func value(of token: String) -> Double? {
        if token.hasPrefix(hexPrefix) {
            return UInt64(token.dropFirst(hexPrefix.count), radix: 16).map { Double($0) }
        }
        return Double(token)
    }
}
