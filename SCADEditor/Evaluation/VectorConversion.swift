import Foundation

/// How OpenSCAD 2026.10.31 reads a value as a vector of numbers for a
/// built-in module's argument (checked by running it,
/// `Spikes/BuiltinModuleValues.md`). Only a number counts as a number here:
/// a `bool` doesn't, and `nan` and `inf` do.
nonisolated enum VectorConversion {

    /// The numbers of a vector of exactly `count` of them; `nil` otherwise.
    static func numbers(_ value: Value, count: Int) -> [Double]? {
        guard case .vector(let elements) = value, elements.count == count else { return nil }
        let numbers = elements.compactMap(\.number)
        return numbers.count == count ? numbers : nil
    }

    /// OpenSCAD's vec3 reading, with its leniency: two elements always
    /// convert, read as zeros when either isn't a number, the third being
    /// zero; three convert when all are numbers. `nil` for anything else.
    static func vec3(_ value: Value) -> [Double]? {
        guard case .vector(let elements) = value else { return nil }
        switch elements.count {
        case 2: return (numbers(value, count: 2) ?? [0, 0]) + [0]
        case 3: return numbers(value, count: 3)
        default: return nil
        }
    }

    /// A vec3 reading whose numbers are all finite.
    static func finiteVec3(_ value: Value) -> Bool {
        vec3(value)?.allSatisfy(\.isFinite) ?? false
    }
}
