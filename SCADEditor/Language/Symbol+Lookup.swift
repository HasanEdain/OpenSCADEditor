import Foundation

/// Symbols found by their first byte, for the lexer.
nonisolated extension Symbol {

    /// A symbol's bytes: its first, and its second if it has one.
    struct Spelling: Sendable {
        let second: UInt8?
        let symbol: Symbol
    }

    /// For each possible first byte, the symbols starting with it, two-byte
    /// ones first (as `allCases` lists them), so the longer wins.
    static let startingWith: [[Spelling]] = {
        var table = [[Spelling]](repeating: [], count: Int(UInt8.max) + 1)
        for symbol in allCases {
            let bytes = Array(symbol.rawValue.utf8)
            guard let first = bytes.first else { continue }
            table[Int(first)].append(Spelling(second: bytes.dropFirst().first, symbol: symbol))
        }
        return table
    }()
}
