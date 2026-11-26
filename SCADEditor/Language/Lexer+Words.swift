import Foundation

/// Numbers and names, matched by OpenSCAD's longest-match rule.
nonisolated extension Lexer {

    /// A number or a name at the current place, whichever is longer (a number
    /// wins a tie, so `0xFF` and `1e3` are numbers but `1e3e` and `2abc` are
    /// names). `nil` if neither starts here.
    mutating func numberOrName() -> TokenKind? {
        let number = numberLength(at: index)
        let name = identifierLength(at: index)
        guard number > 0 || name > 0 else { return nil }
        if number >= name {
            index += number
            return .number
        }
        let text = String(decoding: bytes[index ..< index + name], as: UTF8.self)
        index += name
        return Keyword(rawValue: text).map(TokenKind.keyword) ?? .identifier
    }

    /// The length of the number starting at `start`, or 0: hexadecimal
    /// `0x…` (lower-case `x`), or decimal `1`, `1.`, `1.5`, `.5`, each with
    /// an optional exponent `e3`, `E+2`, `e-3`.
    func numberLength(at start: Int) -> Int {
        if byte(at: start) == Byte.zero, byte(at: start + 1) == Byte.lowerX {
            let digits = run(from: start + 2, where: Self.isHexDigit)
            return digits > 0 ? 2 + digits : 0
        }
        var end = start + run(from: start, where: Self.isDigit)
        let hasWhole = end > start
        if byte(at: end) == Byte.dot {
            let fraction = run(from: end + 1, where: Self.isDigit)
            guard hasWhole || fraction > 0 else { return 0 }
            end += 1 + fraction
        } else if !hasWhole {
            return 0
        }
        if let marker = byte(at: end), marker == Byte.lowerE || marker == Byte.upperE {
            var digitsStart = end + 1
            if let sign = byte(at: digitsStart), sign == Byte.plus || sign == Byte.minus { digitsStart += 1 }
            let exponent = run(from: digitsStart, where: Self.isDigit)
            if exponent > 0 { end = digitsStart + exponent }
        }
        return end - start
    }

    /// The length of the name starting at `start`, or 0. A name is ASCII
    /// letters, digits and `_`, and Unicode letters such as `é`; an emoji is
    /// not part of one.
    func identifierLength(at start: Int) -> Int {
        var end = start
        while end < bytes.count {
            let length = SourceText.sequenceLength(bytes[end])
            guard end + length <= bytes.count, Self.isNameCharacter(bytes[end ..< end + length]) else { break }
            end += length
        }
        return end - start
    }

    private func run(from start: Int, where matches: (UInt8) -> Bool) -> Int {
        var end = start
        while end < bytes.count, matches(bytes[end]) { end += 1 }
        return end - start
    }

    private func byte(at position: Int) -> UInt8? {
        position < bytes.count ? bytes[position] : nil
    }

    static func isNameCharacter(_ sequence: ArraySlice<UInt8>) -> Bool {
        guard let first = sequence.first else { return false }
        if sequence.count == 1 {
            return isDigit(first) || (first | 0x20 >= Byte.lowerA && first | 0x20 <= Byte.lowerZ) || first == Byte.underscore
        }
        let scalar = String(decoding: sequence, as: UTF8.self).unicodeScalars.first
        return scalar?.properties.isAlphabetic == true
    }

    static func isDigit(_ byte: UInt8) -> Bool { byte >= Byte.zero && byte <= Byte.nine }

    static func isHexDigit(_ byte: UInt8) -> Bool {
        isDigit(byte) || (byte | 0x20 >= Byte.lowerA && byte | 0x20 <= Byte.lowerF)
    }
}
