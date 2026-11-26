import Foundation

/// `*` in OpenSCAD 2026.10.31 (checked by running it): numbers; a number
/// and a vector, element by element; and between vectors, by what their
/// first elements are, a dot product, vector by matrix, matrix by vector,
/// or matrix by matrix. A shape that doesn't fit is `undef`, with
/// OpenSCAD's message: the sizes are checked first, then the contents.
nonisolated extension Value {

    static func multiply(_ left: Value, _ right: Value, warn: Warn) -> Value {
        switch (left, right) {
        case (.number(let a), .number(let b)): return .number(a * b)
        case (.vector(let a), .number): return .vector(a.map { multiply($0, right) { _ in } })
        case (.number, .vector(let b)): return .vector(b.map { multiply(left, $0) { _ in } })
        case (.vector(let a), .vector(let b)): return product(a, b, warn: warn)
        default:
            warn("undefined operation (\(left.typeName) * \(right.typeName))")
            return .undef
        }
    }

    private static func product(_ a: [Value], _ b: [Value], warn: Warn) -> Value {
        guard let firstLeft = a.first, let firstRight = b.first else {
            warn("Multiplication is undefined on empty vectors")
            return .undef
        }
        switch (firstLeft, firstRight) {
        case (.number, .number):
            guard a.count == b.count else {
                warn("vector*vector requires matching lengths (\(a.count) != \(b.count))")
                return .undef
            }
            var sum = 0.0
            for (x, y) in zip(a, b) {
                guard case .number(let p) = x, case .number(let q) = y else {
                    warn("undefined operation (\(x.typeName) * \(y.typeName))")
                    return .undef
                }
                sum += p * q
            }
            return .number(sum)
        case (.number, .vector):
            guard a.count == b.count else {
                warn("vector*matrix requires vector length to match matrix row count (\(a.count) != \(b.count))")
                return .undef
            }
            return vectorTimesMatrix(a, b, warn: warn)
        case (.vector(let row), .number):
            guard row.count == b.count else {
                warn("matrix*vector requires matrix column count to match vector length (\(row.count) != \(b.count))")
                return .undef
            }
            guard let matrix = matrix(a, warn: warn), let vector = numbers(b, warn: warn) else { return .undef }
            return .vector(matrix.map { row in .number(zip(row, vector).reduce(0) { $0 + $1.0 * $1.1 }) })
        case (.vector(let row), .vector):
            return matrixTimesMatrix(a, b, columns: row.count, warn: warn)
        default:
            warn("undefined vector*vector multiplication where first elements are types "
                 + "\(firstLeft.typeName) and \(firstRight.typeName)")
            return .undef
        }
    }

    /// A row vector times a matrix: the dot product with each column.
    /// OpenSCAD checks the row and the matrix twice here, so each of their
    /// messages comes twice.
    private static func vectorTimesMatrix(_ row: [Value], _ rows: [Value], warn: Warn) -> Value {
        let twice: Warn = { message in
            warn(message)
            warn(message)
        }
        guard let vector = numbers(row, warn: twice), let matrix = matrix(rows, warn: twice) else { return .undef }
        let columns = matrix.first?.count ?? 0
        return .vector((0 ..< columns).map { column in
            .number(zip(vector, matrix).reduce(0) { sum, pair in sum + pair.0 * (pair.1[safe: column] ?? 0) })
        })
    }

    /// Each row of the left matrix times the right one.
    private static func matrixTimesMatrix(_ left: [Value], _ right: [Value], columns: Int, warn: Warn) -> Value {
        guard columns == right.count else {
            warn("matrix*matrix requires left operand column count to match right operand row count "
                 + "(\(columns) != \(right.count))")
            return .undef
        }
        var result: [Value] = []
        for (index, element) in left.enumerated() {
            guard case .vector(let row) = element, row.count == right.count else {
                let length = if case .vector(let row) = element { row.count } else { 0 }
                warn("matrix*matrix left operand row length does not match right operand row count "
                     + "(\(length) != \(right.count)) at row \(index)")
                return .undef
            }
            let product = vectorTimesMatrix(row, right, warn: warn)
            guard case .vector = product else { return .undef }
            result.append(product)
        }
        return .vector(result)
    }

    /// A vector's numbers, or `nil` with OpenSCAD's message at the first
    /// element that isn't one.
    private static func numbers(_ elements: [Value], warn: Warn) -> [Double]? {
        var numbers: [Double] = []
        for (index, element) in elements.enumerated() {
            guard case .number(let number) = element else {
                warn("Vector must contain only numbers. Problem at index \(index)")
                return nil
            }
            numbers.append(number)
        }
        return numbers
    }

    /// A matrix's rows of numbers, all as long as the first, or `nil` with
    /// OpenSCAD's message at the first row that breaks that.
    private static func matrix(_ rows: [Value], warn: Warn) -> [[Double]]? {
        var matrix: [[Double]] = []
        let width = rows.first.flatMap { if case .vector(let row) = $0 { row.count } else { nil } }
        for (index, element) in rows.enumerated() {
            guard case .vector(let row) = element, row.count == width else {
                warn("Matrix must be rectangular. Problem at row \(index)")
                return nil
            }
            var numbers: [Double] = []
            for (column, value) in row.enumerated() {
                guard case .number(let number) = value else {
                    warn("Matrix must contain only numbers. Problem at row \(index), col \(column)")
                    return nil
                }
                numbers.append(number)
            }
            matrix.append(numbers)
        }
        return matrix
    }
}
