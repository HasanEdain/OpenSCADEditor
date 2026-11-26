import Foundation

/// The built-ins on vectors and their numbers.
nonisolated extension BuiltinFunctions {

    static let lists: [String: ([Value]) -> Value] = [
        "len": length,
        "concat": concat,
        "min": { extreme($0, by: <) },
        "max": { extreme($0, by: >) },
        "norm": norm,
        "cross": cross,
        "lookup": lookup,
    ]

    /// A vector's elements or a string's characters; nothing else, a range
    /// included, has a length.
    private static func length(_ arguments: [Value]) -> Value {
        switch arguments.first {
        case .vector(let elements): .number(Double(elements.count))
        case .string(let text): .number(Double(text.unicodeScalars.count))
        default: .undef
        }
    }

    /// Each vector's elements, and any other value as one element.
    private static func concat(_ arguments: [Value]) -> Value {
        .vector(arguments.flatMap { argument -> [Value] in
            if case .vector(let elements) = argument { return elements }
            return [argument]
        })
    }

    /// `min` and `max`: of one vector's numbers, or of numbers given one each.
    private static func extreme(_ arguments: [Value], by isBetter: (Double, Double) -> Bool) -> Value {
        let candidates: [Value]
        if arguments.count == 1, case .vector(let elements) = arguments[0] {
            candidates = elements
        } else {
            candidates = arguments
        }
        let numbers = candidates.compactMap(\.number)
        guard numbers.count == candidates.count, var best = numbers.first else { return .undef }
        for number in numbers.dropFirst() where isBetter(number, best) { best = number }
        return .number(best)
    }

    private static func numbers(_ value: Value?) -> [Double]? {
        guard case .vector(let elements)? = value else { return nil }
        let numbers = elements.compactMap(\.number)
        return numbers.count == elements.count ? numbers : nil
    }

    private static func norm(_ arguments: [Value]) -> Value {
        guard let vector = numbers(arguments.first) else { return .undef }
        return .number(vector.reduce(0) { $0 + $1 * $1 }.squareRoot())
    }

    private static let crossDimensions = 3
    private static let planeDimensions = 2

    /// Two 3D vectors' cross product, or two 2D vectors' (a number).
    private static func cross(_ arguments: [Value]) -> Value {
        guard let a = numbers(arguments[safe: 0]), let b = numbers(arguments[safe: 1]), a.count == b.count,
              let a0 = a.first, let a1 = a[safe: 1], let b0 = b.first, let b1 = b[safe: 1] else { return .undef }
        if a.count == planeDimensions { return .number(a0 * b1 - a1 * b0) }
        guard a.count == crossDimensions, let a2 = a[safe: 2], let b2 = b[safe: 2] else { return .undef }
        return .vector([a1 * b2 - a2 * b1, a2 * b0 - a0 * b2, a0 * b1 - a1 * b0].map(Value.number))
    }

    /// `lookup(key, [[k, v], …])`: the value at `key`, interpolated between
    /// the nearest keys either side, in any order; past either end, the
    /// nearest end's value. Every pair must be two numbers.
    private static func lookup(_ arguments: [Value]) -> Value {
        guard let key = arguments.first?.number, case .vector(let table)? = arguments[safe: 1],
              let pairs = Optional(table.compactMap(pair)), pairs.count == table.count,
              let first = pairs.first else { return .undef }
        var low = first
        var high = first
        for candidate in pairs.dropFirst() {
            if candidate.key <= key && (candidate.key > low.key || low.key > key) { low = candidate }
            if candidate.key >= key && (candidate.key < high.key || high.key < key) { high = candidate }
        }
        if key <= low.key { return .number(high.value) }
        if key >= high.key { return .number(low.value) }
        let fraction = (key - low.key) / (high.key - low.key)
        return .number(high.value * fraction + low.value * (1 - fraction))
    }

    private static func pair(_ value: Value) -> (key: Double, value: Double)? {
        guard let numbers = numbers(value), numbers.count == planeDimensions,
              let key = numbers.first, let result = numbers.last else { return nil }
        return (key, result)
    }
}
