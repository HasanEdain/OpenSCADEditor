import Foundation

/// One call of a built-in function: its arguments, read with the checks
/// OpenSCAD 2026.10.31 makes, each failure warned in its words (checked by
/// running it) and the result then `undef`.
nonisolated struct BuiltinCall {

    let name: String
    let arguments: [Value]
    let warn: Warn

    /// Whether there are exactly `count` arguments.
    func expect(_ count: Int) -> Bool {
        expect(count ... count, saying: "\(count)")
    }

    /// Whether the argument count is in `counts`; OpenSCAD's message gives
    /// `expected`, which isn't always the range (`log` says 2 of 1 or 2).
    func expect(_ counts: ClosedRange<Int>, saying expected: String) -> Bool {
        guard counts.contains(arguments.count) else {
            countMismatch(expected: expected, found: arguments.count)
            return false
        }
        return true
    }

    func countMismatch(expected: String, found: Int) {
        warn("\(name)() number of parameters does not match: expected \(expected), found \(found)")
    }

    func number(_ index: Int) -> Double? {
        guard let value = arguments[safe: index] else { return nil }
        guard case .number(let number) = value else {
            unconverted("argument \(index)", expected: "number", found: value)
            return nil
        }
        return number
    }

    func vector(_ index: Int) -> [Value]? {
        guard let value = arguments[safe: index] else { return nil }
        guard case .vector(let elements) = value else {
            unconverted("argument \(index)", expected: "vector", found: value)
            return nil
        }
        return elements
    }

    func string(_ index: Int) -> String? {
        guard let value = arguments[safe: index] else { return nil }
        guard case .string(let text) = value else {
            unconverted("argument \(index)", expected: "string", found: value)
            return nil
        }
        return text
    }

    func object(_ index: Int) -> ObjectValue? {
        guard let value = arguments[safe: index] else { return nil }
        guard case .object(let object) = value else {
            unconverted("argument \(index)", expected: "object", found: value)
            return nil
        }
        return object
    }

    /// `where` is `argument 0` or `vector element 1`.
    func unconverted(_ place: String, expected: String, found value: Value) {
        warn("\(name)() parameter could not be converted: \(place): expected \(expected), "
             + "found \(value.typeName) (\(value.echoed))")
    }
}
