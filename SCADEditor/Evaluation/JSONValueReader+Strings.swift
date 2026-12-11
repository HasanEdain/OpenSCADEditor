import Foundation

/// Strings, read strictly as OpenSCAD's JSON reader reads them: no raw
/// control characters, `\u` surrogates paired, and valid UTF-8.
nonisolated extension JSONValueReader {

    /// The string at the reader, past its closing quote.
    mutating func string() throws(Failure) -> String {
        index += 1
        var utf8: [UInt8] = []
        while true {
            guard let byte = current else { throw failure("'\"' to close the string") }
            index += 1
            switch byte {
            case UInt8(ascii: "\""):
                guard let text = String(validating: utf8, as: UTF8.self) else {
                    throw Failure(reason: "invalid UTF-8 in the string ending at byte \(index)")
                }
                return text
            case UInt8(ascii: "\\"):
                utf8 += try escape()
            case ..<Self.firstControlCharacter:
                throw Failure(reason: String(format: "control character U+%04X at byte %d must be escaped", byte, index))
            default:
                utf8.append(byte)
            }
        }
    }

    /// The UTF-8 of the escape after a backslash.
    private mutating func escape() throws(Failure) -> [UInt8] {
        guard let byte = current else { throw failure("an escape") }
        index += 1
        switch byte {
        case UInt8(ascii: "\""), UInt8(ascii: "\\"), UInt8(ascii: "/"): return [byte]
        case UInt8(ascii: "b"): return [0x08]
        case UInt8(ascii: "f"): return [0x0C]
        case UInt8(ascii: "n"): return [0x0A]
        case UInt8(ascii: "r"): return [0x0D]
        case UInt8(ascii: "t"): return [0x09]
        case UInt8(ascii: "u"): return Array(String(Character(try escapedScalar())).utf8)
        default:
            index -= 1
            throw failure("an escape")
        }
    }

    /// `\uXXXX`, joined with a following low surrogate when it is a high one.
    private mutating func escapedScalar() throws(Failure) -> Unicode.Scalar {
        let first = try hexCode()
        switch first {
        case 0xD800 ... 0xDBFF:
            guard bytes[index...].starts(with: Array("\\u".utf8)) else {
                throw Failure(reason: "surrogate U+D800..U+DBFF must be followed by U+DC00..U+DFFF at byte \(index)")
            }
            index += 2
            let second = try hexCode()
            guard (0xDC00 ... 0xDFFF).contains(second),
                  let scalar = Unicode.Scalar(0x10000 + ((first - 0xD800) << 10) + (second - 0xDC00)) else {
                throw Failure(reason: "surrogate U+D800..U+DBFF must be followed by U+DC00..U+DFFF at byte \(index)")
            }
            return scalar
        default:
            guard let scalar = Unicode.Scalar(first) else {
                throw Failure(reason: "surrogate U+DC00..U+DFFF must follow U+D800..U+DBFF at byte \(index)")
            }
            return scalar
        }
    }

    /// The four hex digits at the reader.
    private mutating func hexCode() throws(Failure) -> UInt32 {
        var code: UInt32 = 0
        for _ in 0 ..< 4 {
            guard let byte = current, let digit = Character(Unicode.Scalar(byte)).hexDigitValue else {
                throw failure("four hex digits after '\\u'")
            }
            code = code * 16 + UInt32(digit)
            index += 1
        }
        return code
    }
}
