import Foundation

/// A source file's text and the conversions between its three ways of naming a
/// place in it: UTF-8 offsets (the file, and the parser), UTF-16 offsets
/// (TextKit's `NSRange`s) and line/column (messages).
///
/// A line ends at `\n`; a `\r` before it belongs to the line ending, and a
/// lone `\r` is ordinary text, as in OpenSCAD's own line counting. Text that
/// ends with `\n` has an empty last line after it.
///
/// Each line's start is cached in both units at `init`, so a conversion is a
/// binary search for the line and a walk within it.
nonisolated struct SourceText: Sendable {

    let text: String
    /// Which file this is.
    let file: SourceFileID
    let bytes: [UInt8]
    /// The UTF-8 offset at which each line starts; the first is 0.
    private let lineStarts: [Int]
    /// The UTF-16 offset at which each line starts.
    private let lineStartsUTF16: [Int]
    let utf16Count: Int

    init(_ text: String, file: SourceFileID = .unsaved) {
        self.text = text
        self.file = file
        let bytes = Array(text.utf8)
        var starts = [0], starts16 = [0], utf16 = 0, index = 0
        while index < bytes.count {
            let byte = bytes[index]
            let length = Self.sequenceLength(byte)
            utf16 += length == 4 ? 2 : 1
            index += length
            if byte == Self.newline {
                starts.append(index)
                starts16.append(utf16)
            }
        }
        self.bytes = bytes
        lineStarts = starts
        lineStartsUTF16 = starts16
        utf16Count = utf16
    }

    static let newline: UInt8 = 0x0A
    static let carriageReturn: UInt8 = 0x0D

    var end: SourceOffset { SourceOffset(utf8: bytes.count) }
    var lineCount: Int { lineStarts.count }

    /// The line (from 0) holding `offset`.
    func lineIndex(of offset: SourceOffset) -> Int {
        Self.lastIndex(in: lineStarts, notAfter: offset.utf8)
    }

    /// Where line `index` (from 0) starts, in UTF-16; past the last line,
    /// the text's end.
    func utf16Start(ofLine index: Int) -> Int {
        index < lineStartsUTF16.count ? lineStartsUTF16[max(0, index)] : utf16Count
    }

    /// Whether `offset` lies within the text and between two characters, not
    /// inside a multi-byte one.
    func isBoundary(_ offset: SourceOffset) -> Bool {
        let value = offset.utf8
        guard value >= 0, value <= bytes.count else { return false }
        return value == bytes.count || !Self.isContinuation(bytes[value])
    }

    // MARK: UTF-8 ⇄ UTF-16

    func utf16Offset(of offset: SourceOffset) -> Int? {
        guard isBoundary(offset) else { return nil }
        let line = Self.lastIndex(in: lineStarts, notAfter: offset.utf8)
        return lineStartsUTF16[line] + utf16Units(from: lineStarts[line], to: offset.utf8)
    }

    /// `nil` outside the text or between the two halves of a surrogate pair.
    func offset(utf16 value: Int) -> SourceOffset? {
        guard value >= 0, value <= utf16Count else { return nil }
        let line = Self.lastIndex(in: lineStartsUTF16, notAfter: value)
        var index = lineStarts[line], units = lineStartsUTF16[line]
        while units < value, index < bytes.count {
            let length = Self.sequenceLength(bytes[index])
            units += length == 4 ? 2 : 1
            index += length
        }
        return units == value ? SourceOffset(utf8: index) : nil
    }

    func utf16Range(of range: SourceRange) -> NSRange? {
        guard let start = utf16Offset(of: range.start), let end = utf16Offset(of: range.end) else { return nil }
        return NSRange(location: start, length: end - start)
    }

    func range(utf16 range: NSRange) -> SourceRange? {
        guard range.location != NSNotFound,
              let start = offset(utf16: range.location),
              let end = offset(utf16: range.location + range.length) else { return nil }
        return SourceRange(start: start, end: end)
    }

    // MARK: UTF-8 ⇄ line and column

    func position(of offset: SourceOffset) -> SourcePosition? {
        guard isBoundary(offset) else { return nil }
        let line = Self.lastIndex(in: lineStarts, notAfter: offset.utf8)
        let scalars = bytes[lineStarts[line] ..< offset.utf8].count(where: { !Self.isContinuation($0) })
        return SourcePosition(line: line + 1, column: scalars + 1)
    }

    /// `nil` for a line that doesn't exist or a column past the line's end.
    func offset(of position: SourcePosition) -> SourceOffset? {
        guard let content = lineRange(position.line), position.column >= 1 else { return nil }
        var index = content.start.utf8, column = 1
        while column < position.column {
            guard index < content.end.utf8 else { return nil }
            index += Self.sequenceLength(bytes[index])
            column += 1
        }
        return SourceOffset(utf8: index)
    }

    /// Line `number`'s text, counted from 1, without its line ending.
    func lineRange(_ number: Int) -> SourceRange? {
        guard number >= 1, number <= lineCount else { return nil }
        let start = lineStarts[number - 1]
        var end = number < lineCount ? lineStarts[number] - 1 : bytes.count
        if end > start, number < lineCount, bytes[end - 1] == Self.carriageReturn { end -= 1 }
        return SourceRange(start: SourceOffset(utf8: start), end: SourceOffset(utf8: end))
    }

    func string(in range: SourceRange) -> String {
        String(decoding: bytes[range.start.utf8 ..< range.end.utf8], as: UTF8.self)
    }

    // MARK: Helpers

    private func utf16Units(from start: Int, to end: Int) -> Int {
        bytes[start ..< end].reduce(0) { units, byte in
            Self.isContinuation(byte) ? units : units + (Self.sequenceLength(byte) == 4 ? 2 : 1)
        }
    }

    /// How many bytes the UTF-8 sequence starting with `lead` takes.
    static func sequenceLength(_ lead: UInt8) -> Int {
        switch lead {
        case 0xF0...: 4
        case 0xE0...: 3
        case 0xC0...: 2
        default: 1
        }
    }

    static func isContinuation(_ byte: UInt8) -> Bool {
        byte & 0b1100_0000 == 0b1000_0000
    }

    /// The last index whose value is at most `value`; `values` is sorted and
    /// starts with 0, and `value` is at least 0.
    static func lastIndex(in values: [Int], notAfter value: Int) -> Int {
        var low = 0, high = values.count - 1
        while low < high {
            let middle = (low + high + 1) / 2
            if values[middle] <= value { low = middle } else { high = middle - 1 }
        }
        return low
    }
}
