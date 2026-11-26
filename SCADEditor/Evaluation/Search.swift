import Foundation

/// `search(match, table, num_returns_per_match = 1, index_col_num = 0)`, as
/// OpenSCAD 2026.10.31 answers it (checked by running it).
///
/// - A number: the indices of the rows that equal it, a vector row compared
///   by its `index_col_num` element; a flat list, at most `num` of them.
/// - A string: each of its characters searched for, in a string's
///   characters or in vector rows' `index_col_num` element. With `num` 1,
///   each found character's first index, flat, a missing one skipped;
///   otherwise a list per character, empty when it isn't found.
/// - A vector: each element searched for, a vector element compared with
///   whole rows. With `num` 1, each one's first index or `[]`; otherwise a
///   list per element.
///
/// `num` 0 or less means every match. A bool or `undef` match is `undef`.
/// Searching for a string's characters among rows that aren't all vectors
/// warns at the first that isn't, and finds nothing.
nonisolated enum Search {

    private static let defaultMatches = 1

    static func search(_ call: BuiltinCall) -> Value {
        let arguments = call.arguments
        guard let match = arguments.first, let table = arguments[safe: 1] else { return .undef }
        let limit = arguments[safe: 2]?.number.flatMap(Value.integer).flatMap { Int(exactly: $0) } ?? defaultMatches
        let column = arguments[safe: 3]?.number.flatMap(Value.integer).flatMap { Int(exactly: $0) } ?? 0
        let rows: [Value]
        switch table {
        case .vector(let elements): rows = elements
        case .string(let text): rows = text.unicodeScalars.map { .string(String($0)) }
        default: return .vector([])
        }
        switch match {
        case .number:
            return .vector(indices(of: match, in: rows, column: column, limit: limit).map(index))
        case .string(let text):
            let isText = if case .string = table { true } else { false }
            if !isText, let bad = rows.firstIndex(where: { if case .vector = $0 { false } else { true } }) {
                call.warn("Invalid entry in search vector at index \(bad), required number of values in the entry: 1. "
                          + "Invalid entry: \(rows[bad].echoed)")
                return .vector([])
            }
            let found = text.unicodeScalars.map {
                indices(of: .string(String($0)), in: rows, column: column, limit: limit)
            }
            if limit == 1 { return .vector(found.compactMap(\.first).map(index)) }
            return .vector(found.map { .vector($0.map(index)) })
        case .vector(let elements):
            let found = elements.map { indices(of: $0, in: rows, column: column, limit: limit) }
            if limit == 1 { return .vector(found.map { $0.first.map(index) ?? .vector([]) }) }
            return .vector(found.map { .vector($0.map(index)) })
        default:
            return .undef
        }
    }

    /// The rows matching `value`, at most `limit` of them (all for 0 or less).
    private static func indices(of value: Value, in rows: [Value], column: Int, limit: Int) -> [Int] {
        var found: [Int] = []
        for (position, row) in rows.enumerated() {
            if limit > 0, found.count >= limit { break }
            if key(row, column: column, comparedWith: value)?.equals(value) == true { found.append(position) }
        }
        return found
    }

    /// What of `row` is compared: a vector row's `column` element, unless the
    /// value sought is itself a vector; any other row itself, at column 0.
    private static func key(_ row: Value, column: Int, comparedWith value: Value) -> Value? {
        if case .vector(let elements) = row {
            if case .vector = value { return row }
            return elements[safe: column]
        }
        return column == 0 ? row : nil
    }

    private static func index(_ position: Int) -> Value { .number(Double(position)) }
}
