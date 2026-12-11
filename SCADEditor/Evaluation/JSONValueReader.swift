import Foundation

/// Reads JSON as `import()` does in OpenSCAD 2026.10.31, whose reader
/// (nlohmann's) this matches where they could differ (checked by running
/// it): a leading byte-order mark is skipped; strings are strict (no raw
/// control characters, surrogates paired, valid UTF-8); a number too large
/// for a double fails when `import()` reads it. It reads into a `JSONNode`, members in the file's
/// order and repeats kept, which `import()` turns into a value
/// (`JSONNode.value`) and a parameter-set file lists its sets from.
/// How much it reads, and what it refuses, follows the `JSONReading`.
/// Written here, not with `JSONSerialization`, which keeps a repeated key's
/// first value, takes trailing commas and refuses trailing data (decided
/// 2026-12-10).
nonisolated struct JSONValueReader {

    /// Why the text isn't JSON, for `Failed to parse file '…': <reason>`.
    struct Failure: Error, Equatable {
        let reason: String
    }

    /// Values nest no deeper than this. The reader keeps its own stack, so
    /// any depth is safe to read, but printing and comparing a value
    /// recurse, and must stay within the smallest thread's stack.
    static let maximumDepth = 256

    private static let byteOrderMark: [UInt8] = [0xEF, 0xBB, 0xBF]
    static let firstControlCharacter: UInt8 = 0x20

    /// An array or object still being read.
    private enum Open {
        case array([JSONNode])
        /// Its members so far, in order, and the key whose value is being read.
        case object(members: [JSONNode.Member], key: String)
    }

    // Read by `JSONValueReader+Strings` too, so not private.
    let bytes: [UInt8]
    private let reading: JSONReading
    var index: Int

    /// The first JSON value in `data`, as `import()` reads it.
    static func value(of data: Data) throws(Failure) -> Value {
        try node(of: data, reading: .importFunction).value
    }

    /// The JSON value in `data`, read as `reading` says.
    static func node(of data: Data, reading: JSONReading) throws(Failure) -> JSONNode {
        var reader = JSONValueReader(bytes: Array(data), reading: reading)
        reader.skipWhitespace()
        guard reader.index < reader.bytes.count else { throw Failure(reason: "the file is empty") }
        let node = try reader.document()
        guard reading.readsAlone else { return node }
        reader.skipWhitespace()
        guard reader.current == nil else { throw reader.failure("nothing more after the value") }
        return node
    }

    private init(bytes: [UInt8], reading: JSONReading) {
        self.bytes = bytes
        self.reading = reading
        index = bytes.starts(with: Self.byteOrderMark) ? Self.byteOrderMark.count : 0
    }

    var current: UInt8? { bytes[safe: index] }

    private mutating func skipWhitespace() {
        while let byte = current, byte == 0x20 || byte == 0x09 || byte == 0x0A || byte == 0x0D { index += 1 }
    }

    func failure(_ expected: String) -> Failure {
        guard let byte = current else { return Failure(reason: "unexpected end of file; expected \(expected)") }
        let shown = byte >= Self.firstControlCharacter && byte < 0x7F
            ? "'\(Character(Unicode.Scalar(byte)))'" : String(format: "byte 0x%02X", byte)
        return Failure(reason: "unexpected \(shown) at byte \(index + 1); expected \(expected)")
    }

    /// Reads one value, nested values with a stack of its own rather than
    /// by recursion, so no input can exhaust the thread's stack.
    private mutating func document() throws(Failure) -> JSONNode {
        var open: [Open] = []
        while true {
            skipWhitespace()
            guard let byte = current else { throw failure("a value") }
            var finished: JSONNode
            if byte == UInt8(ascii: "[") || byte == UInt8(ascii: "{") {
                guard open.count < Self.maximumDepth else {
                    throw Failure(reason: "nested deeper than \(Self.maximumDepth) at byte \(index + 1)")
                }
                index += 1
                skipWhitespace()
                if byte == UInt8(ascii: "[") {
                    guard current == UInt8(ascii: "]") else { open.append(.array([])); continue }
                    index += 1
                    finished = .array([])
                } else {
                    guard current == UInt8(ascii: "}") else { open.append(.object(members: [], key: try key())); continue }
                    index += 1
                    finished = .object([])
                }
            } else {
                finished = try scalar(byte)
            }
            // The finished value joins its container, closing each container it ends.
            while true {
                guard var top = open.popLast() else { return finished }
                switch top {
                case .array(var elements):
                    elements.append(finished)
                    top = .array(elements)
                case .object(var members, let key):
                    members.append(JSONNode.Member(name: key, value: finished))
                    top = .object(members: members, key: key)
                }
                skipWhitespace()
                if current == UInt8(ascii: ",") {
                    index += 1
                    if case .object(let members, _) = top {
                        skipWhitespace()
                        top = .object(members: members, key: try key())
                    }
                    open.append(top)
                    break
                }
                switch top {
                case .array(let elements):
                    try expect(UInt8(ascii: "]"), "',' or ']'")
                    finished = .array(elements)
                case .object(let members, _):
                    try expect(UInt8(ascii: "}"), "',' or '}'")
                    finished = .object(members)
                }
            }
        }
    }

    /// An object's key and its colon.
    private mutating func key() throws(Failure) -> String {
        guard current == UInt8(ascii: "\"") else { throw failure("a key in quotes") }
        let name = try string()
        skipWhitespace()
        try expect(UInt8(ascii: ":"), "':'")
        return name
    }

    /// A string, number, `true`, `false` or `null`, starting with `byte`.
    private mutating func scalar(_ byte: UInt8) throws(Failure) -> JSONNode {
        switch byte {
        case UInt8(ascii: "\""): return .string(try string())
        case UInt8(ascii: "t"): try literal("true"); return .bool(true)
        case UInt8(ascii: "f"): try literal("false"); return .bool(false)
        case UInt8(ascii: "n"): try literal("null"); return .null
        case UInt8(ascii: "-"), UInt8(ascii: "0") ... UInt8(ascii: "9"): return try number()
        default: throw failure("a value")
        }
    }

    private mutating func literal(_ word: String) throws(Failure) {
        let expected = Array(word.utf8)
        guard bytes[index...].starts(with: expected) else { throw Failure(reason: "invalid literal at byte \(index + 1)") }
        index += expected.count
    }

    private mutating func expect(_ byte: UInt8, _ description: String) throws(Failure) {
        guard current == byte else { throw failure(description) }
        index += 1
    }

    private mutating func number() throws(Failure) -> JSONNode {
        let start = index
        if current == UInt8(ascii: "-") { index += 1 }
        if current == UInt8(ascii: "0") {
            index += 1
        } else {
            guard digits() > 0 else { throw failure("a digit") }
        }
        if current == UInt8(ascii: ".") {
            index += 1
            guard digits() > 0 else { throw failure("a digit after '.'") }
        }
        if current == UInt8(ascii: "e") || current == UInt8(ascii: "E") {
            index += 1
            if current == UInt8(ascii: "+") || current == UInt8(ascii: "-") { index += 1 }
            guard digits() > 0 else { throw failure("an exponent's digit") }
        }
        let text = String(decoding: bytes[start ..< index], as: UTF8.self)
        guard let number = Double(text), number.isFinite || !reading.refusesOverflow else {
            throw Failure(reason: "number overflow parsing '\(text)'")
        }
        return .number(number)
    }

    /// Skips the digits at the reader; how many there were.
    private mutating func digits() -> Int {
        let start = index
        while let byte = current, byte >= UInt8(ascii: "0"), byte <= UInt8(ascii: "9") { index += 1 }
        return index - start
    }
}
