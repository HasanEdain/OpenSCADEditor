import Foundation

/// The built-ins on vectors and their numbers.
nonisolated extension BuiltinFunctions {

    static let lists: [String: (BuiltinCall) -> Value] = [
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
    private static func length(_ call: BuiltinCall) -> Value {
        guard call.expect(1), let value = call.arguments.first else { return .undef }
        switch value {
        case .vector(let elements): return .number(Double(elements.count))
        case .string(let text): return .number(Double(text.unicodeScalars.count))
        case .object(let object): return .number(Double(object.count))
        default:
            call.unconverted("argument 0", expected: "string", found: value)
            return .undef
        }
    }

    /// Each vector's elements, and any other value as one element.
    private static func concat(_ call: BuiltinCall) -> Value {
        .vector(call.arguments.flatMap { argument -> [Value] in
            if case .vector(let elements) = argument { return elements }
            return [argument]
        })
    }

    /// `min` and `max`: of one vector's numbers, or of numbers given one each.
    private static func extreme(_ call: BuiltinCall, by isBetter: (Double, Double) -> Bool) -> Value {
        guard !call.arguments.isEmpty else {
            call.countMismatch(expected: "at least 1", found: 0)
            return .undef
        }
        var numbers: [Double] = []
        if call.arguments.count == 1, case .vector(let elements) = call.arguments[0] {
            guard !elements.isEmpty else {
                call.countMismatch(expected: "at least 1 vector element", found: 0)
                return .undef
            }
            for (index, element) in elements.enumerated() {
                guard case .number(let number) = element else {
                    call.unconverted("vector element \(index)", expected: "number", found: element)
                    return .undef
                }
                numbers.append(number)
            }
        } else {
            for index in call.arguments.indices {
                guard let number = call.number(index) else { return .undef }
                numbers.append(number)
            }
        }
        guard var best = numbers.first else { return .undef }
        for number in numbers.dropFirst() where isBetter(number, best) { best = number }
        return .number(best)
    }

    private static func numbers(_ elements: [Value]) -> [Double]? {
        let numbers = elements.compactMap(\.number)
        return numbers.count == elements.count ? numbers : nil
    }

    private static func norm(_ call: BuiltinCall) -> Value {
        guard call.expect(1), let elements = call.vector(0) else { return .undef }
        guard let vector = numbers(elements) else {
            call.warn("Incorrect arguments to norm()")
            return .undef
        }
        return .number(vector.reduce(0) { $0 + $1 * $1 }.squareRoot())
    }

    private static let crossDimensions = 3
    private static let planeDimensions = 2

    /// Two 3D vectors' cross product, or two 2D vectors' (a number).
    private static func cross(_ call: BuiltinCall) -> Value {
        guard call.expect(2), let left = call.vector(0), let right = call.vector(1) else { return .undef }
        guard left.count == right.count, left.count == planeDimensions || left.count == crossDimensions else {
            call.warn("Invalid vector size of parameter for cross()")
            return .undef
        }
        guard let a = numbers(left), let b = numbers(right), let a0 = a.first, let a1 = a[safe: 1],
              let b0 = b.first, let b1 = b[safe: 1] else {
            call.warn("Invalid value in parameter vector for cross()")
            return .undef
        }
        guard let a2 = a[safe: 2], let b2 = b[safe: 2] else { return .number(a0 * b1 - a1 * b0) }
        return .vector([a1 * b2 - a2 * b1, a2 * b0 - a0 * b2, a0 * b1 - a1 * b0].map(Value.number))
    }

    /// `lookup(key, [[k, v], …])`: the value at `key`, interpolated between
    /// the nearest keys either side, in any order; past either end, the
    /// nearest end's value. The first entry must be two numbers; a later one
    /// that isn't is skipped.
    private static func lookup(_ call: BuiltinCall) -> Value {
        guard call.expect(2), let key = call.number(0), let table = call.vector(1),
              let first = table.first.flatMap(pair) else { return .undef }
        var low = first
        var high = first
        for candidate in table.dropFirst().compactMap(pair) {
            if candidate.key <= key && (candidate.key > low.key || low.key > key) { low = candidate }
            if candidate.key >= key && (candidate.key < high.key || high.key < key) { high = candidate }
        }
        if key <= low.key { return .number(high.value) }
        if key >= high.key { return .number(low.value) }
        let fraction = (key - low.key) / (high.key - low.key)
        return .number(high.value * fraction + low.value * (1 - fraction))
    }

    private static func pair(_ value: Value) -> (key: Double, value: Double)? {
        guard case .vector(let elements) = value, let numbers = numbers(elements), numbers.count == planeDimensions,
              let key = numbers.first, let result = numbers.last else { return nil }
        return (key, result)
    }
}
