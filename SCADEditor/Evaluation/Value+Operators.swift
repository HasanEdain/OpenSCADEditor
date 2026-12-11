import Foundation

/// OpenSCAD 2026.10.31's operators on values (checked by running it). An
/// operation on types it doesn't take is `undef`; `Value+OperatorWarnings`
/// adds the warnings OpenSCAD gives.
nonisolated extension Value {

    /// A binary operator other than `&&` and `||`, which short-circuit,
    /// without warnings, as an element of a vector is worked out.
    static func binary(_ symbol: Symbol, _ left: Value, _ right: Value) -> Value {
        switch symbol {
        case .plus: add(left, right, +)
        case .minus: add(left, right, -)
        case .star: multiply(left, right) { _ in }
        case .slash: divide(left, right)
        case .percent: numeric(left, right) { fmod($0, $1) }
        case .caret: numeric(left, right) { pow($0, $1) }
        case .equal: .bool(left.equals(right))
        case .notEqual: .bool(!left.equals(right))
        case .less, .lessOrEqual, .greater, .greaterOrEqual: ordered(symbol, left, right)
        case .bitAnd: integers(left, right) { $0 & $1 }
        case .bitOr: integers(left, right) { $0 | $1 }
        case .shiftLeft: integers(left, right) { $0 << $1 }
        case .shiftRight: integers(left, right) { $0 >> $1 }
        default: .undef
        }
    }

    static func unary(_ symbol: Symbol, _ operand: Value) -> Value {
        switch (symbol, operand) {
        case (.bang, _): .bool(!operand.isTruthy)
        case (.plus, .number), (.plus, .vector): operand
        case (.minus, .number(let value)): .number(-value)
        case (.minus, .vector(let elements)): .vector(elements.map { unary(.minus, $0) })
        case (.bitNot, .number(let value)): Self.integer(value).map { .number(Double(~$0)) } ?? .undef
        default: .undef
        }
    }

    /// `==`: the same type and value; vectors element by element, so `1 ==
    /// true` is false and `nan` equals nothing.
    func equals(_ other: Value) -> Bool {
        switch (self, other) {
        case (.vector(let left), .vector(let right)):
            left.count == right.count && zip(left, right).allSatisfy { $0.equals($1) }
        case (.range(let left), .range(let right)):
            left.begin == right.begin && left.step == right.step && left.end == right.end
        case (.object(let left), .object(let right)):
            left.equals(right)
        default:
            self == other
        }
    }

    /// `<`, `<=`, `>`, `>=`: numbers directly (so `nan` is unordered),
    /// everything else by `compare`.
    private static func ordered(_ symbol: Symbol, _ left: Value, _ right: Value) -> Value {
        if case .number(let a) = left, case .number(let b) = right {
            switch symbol {
            case .less: return .bool(a < b)
            case .lessOrEqual: return .bool(a <= b)
            case .greater: return .bool(a > b)
            default: return .bool(a >= b)
            }
        }
        guard let order = left.compare(right) else { return .undef }
        switch symbol {
        case .less: return .bool(order < 0)
        case .lessOrEqual: return .bool(order <= 0)
        case .greater: return .bool(order > 0)
        default: return .bool(order >= 0)
        }
    }

    /// The order of two numbers, strings, bools, or vectors (element by
    /// element, a prefix first); `nil` for any other pair.
    func compare(_ other: Value) -> Int? {
        switch (self, other) {
        case (.number(let left), .number(let right)): order(left, right)
        case (.string(let left), .string(let right)):
            left.unicodeScalars.lexicographicallyPrecedes(right.unicodeScalars) ? -1
                : right.unicodeScalars.lexicographicallyPrecedes(left.unicodeScalars) ? 1 : 0
        case (.bool(let left), .bool(let right)): order(left ? 1 : 0, right ? 1 : 0)
        case (.vector(let left), .vector(let right)):
            Self.compare(left, right)
        default: nil
        }
    }

    private static func compare(_ left: [Value], _ right: [Value]) -> Int? {
        for (a, b) in zip(left, right) {
            guard let order = a.compare(b) else { return nil }
            if order != 0 { return order }
        }
        return left.count == right.count ? 0 : left.count < right.count ? -1 : 1
    }

    /// `+` and `-`: numbers, or vectors element by element to the shorter one.
    private static func add(_ left: Value, _ right: Value, _ operation: (Double, Double) -> Double) -> Value {
        switch (left, right) {
        case (.number(let a), .number(let b)): .number(operation(a, b))
        case (.vector(let a), .vector(let b)): .vector(zip(a, b).map { add($0, $1, operation) })
        default: .undef
        }
    }

    private static func divide(_ left: Value, _ right: Value) -> Value {
        switch (left, right) {
        case (.number(let a), .number(let b)): .number(a / b)
        case (.vector(let a), .number): .vector(a.map { divide($0, right) })
        case (.number, .vector(let b)): .vector(b.map { divide(left, $0) })
        default: .undef
        }
    }

    private static func numeric(_ left: Value, _ right: Value, _ operation: (Double, Double) -> Double) -> Value {
        guard case .number(let a) = left, case .number(let b) = right else { return .undef }
        return .number(operation(a, b))
    }

    /// Bitwise operators work on the numbers' integer parts, as 64-bit
    /// integers; a number outside that range has none.
    private static func integers(_ left: Value, _ right: Value, _ operation: (Int64, Int64) -> Int64) -> Value {
        guard let a = left.number.flatMap(integer), let b = right.number.flatMap(integer) else { return .undef }
        return .number(Double(operation(a, b)))
    }

    static func integer(_ value: Double) -> Int64? {
        Int64(exactly: value.rounded(.towardZero))
    }

    private func order<T: Comparable>(_ left: T, _ right: T) -> Int {
        left < right ? -1 : left > right ? 1 : 0
    }
}
