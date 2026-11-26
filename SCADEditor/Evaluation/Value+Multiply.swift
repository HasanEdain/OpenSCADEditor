import Foundation

/// `*` in OpenSCAD 2026.10.31 (checked by running it): numbers; a number
/// and a vector, element by element; and between vectors, by what their
/// first elements are, a dot product, vector by matrix, matrix by vector, or
/// matrix by matrix. Anything else, mismatched lengths included, is `undef`.
nonisolated extension Value {

    static func multiply(_ left: Value, _ right: Value) -> Value {
        switch (left, right) {
        case (.number(let a), .number(let b)): return .number(a * b)
        case (.vector(let a), .number): return .vector(a.map { multiply($0, right) })
        case (.number, .vector(let b)): return .vector(b.map { multiply(left, $0) })
        case (.vector(let a), .vector(let b)):
            guard let firstLeft = a.first, let firstRight = b.first else { return .undef }
            switch (firstLeft, firstRight) {
            case (.number, .number): return dot(a, b).map(Value.number) ?? .undef
            case (.number, .vector): return vectorTimesMatrix(a, b)
            case (.vector, .number): return .vector(a.map { row in multiply(row, right) })
                .allNumbersOrUndef
            case (.vector, .vector): return .vector(a.map { row in multiply(row, right) })
            default: return .undef
            }
        default: return .undef
        }
    }

    /// The dot product of two vectors of numbers of the same length.
    private static func dot(_ a: [Value], _ b: [Value]) -> Double? {
        guard a.count == b.count else { return nil }
        var sum = 0.0
        for (x, y) in zip(a, b) {
            guard case .number(let p) = x, case .number(let q) = y else { return nil }
            sum += p * q
        }
        return sum
    }

    /// A row vector times a matrix: the dot product with each column.
    private static func vectorTimesMatrix(_ row: [Value], _ matrix: [Value]) -> Value {
        guard row.count == matrix.count else { return .undef }
        var rows: [[Value]] = []
        for element in matrix {
            guard case .vector(let elements) = element else { return .undef }
            rows.append(elements)
        }
        let columns = rows.map(\.count).min() ?? 0
        var result: [Value] = []
        for column in 0 ..< columns {
            guard let value = dot(row, rows.compactMap { $0[safe: column] }) else { return .undef }
            result.append(.number(value))
        }
        return .vector(result)
    }

    /// A matrix times a vector is a number per row; a row that isn't one
    /// makes the whole product `undef`.
    private var allNumbersOrUndef: Value {
        guard case .vector(let elements) = self, elements.allSatisfy({ $0.number != nil }) else { return .undef }
        return self
    }
}
