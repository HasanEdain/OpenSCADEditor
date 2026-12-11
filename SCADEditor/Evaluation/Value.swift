import Foundation

/// An OpenSCAD value, as 2026.10.31 has them.
nonisolated enum Value: Equatable {
    case undef
    case bool(Bool)
    /// OpenSCAD's numbers are doubles; `inf` and `nan` are numbers too.
    case number(Double)
    case string(String)
    case vector([Value])
    case range(RangeValue)
    case function(FunctionValue)
    /// Made by experimental builtins (`import()` of JSON, `object()`).
    case object(ObjectValue)

    /// Whether the value counts as true in a condition: `undef`, `false`, 0,
    /// `""`, `[]` and an empty object are false; everything else, `nan`
    /// included, is true.
    var isTruthy: Bool {
        switch self {
        case .undef: false
        case .bool(let value): value
        case .number(let value): value != 0
        case .string(let value): !value.isEmpty
        case .vector(let elements): !elements.isEmpty
        case .object(let object): !object.isEmpty
        case .range, .function: true
        }
    }

    /// The name OpenSCAD's messages give the value's type.
    var typeName: String {
        switch self {
        case .undef: "undefined"
        case .bool: "bool"
        case .number: "number"
        case .string: "string"
        case .vector: "vector"
        case .range: "range"
        case .function: "function"
        case .object: "object"
        }
    }

    var number: Double? {
        if case .number(let value) = self { value } else { nil }
    }

    /// The elements a `for` steps through: a vector's elements, a range's
    /// values, a string's characters, an object's names, nothing for
    /// `undef`, and any other value once. `nil` for a range with too many
    /// values. (`each` takes an object whole: `Evaluator.eachIterated`.)
    var iterated: [Value]? {
        switch self {
        case .undef: []
        case .vector(let elements): elements
        case .range(let range): range.values.map { $0.map(Value.number) }
        case .string(let text): text.unicodeScalars.map { .string(String($0)) }
        case .object(let object): object.names.map(Value.string)
        default: [self]
        }
    }
}
