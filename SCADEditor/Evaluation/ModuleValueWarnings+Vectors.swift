import Foundation

/// The vector conversions of `cube`, `square`, `translate`, `mirror`,
/// `scale`, `rotate` and `import`'s `origin`. Each value is written as
/// `echo` writes it.
nonisolated extension ModuleValueWarnings {

    /// `cube`'s and `square`'s size: `undef`, any number, or exactly
    /// `count` numbers.
    static func size(of module: String, _ size: Value, count: Int) -> [String] {
        switch size {
        case .undef, .number: return []
        default:
            guard VectorConversion.numbers(size, count: count) == nil else { return [] }
            return ["Unable to convert \(module)(size=\(size.echoed), ...) parameter to a number or a vec\(count) of numbers"]
        }
    }

    /// `translate`'s and `mirror`'s message.
    static func vecMessage(_ module: String, _ v: Value) -> String {
        "Unable to convert \(module)(\(v.echoed)) parameter to a vec3 or vec2 of numbers"
    }

    /// `scale`: any number, or a vec3 reading.
    static func scale(_ v: Value) -> [String] {
        if case .number = v { return [] }
        guard VectorConversion.vec3(v) == nil else { return [] }
        return ["Unable to convert scale(\(v.echoed)) parameter to a number or a vec3 or vec2 of numbers"]
    }

    /// `import`'s `origin`: `undef`, or exactly two finite numbers.
    static func origin(_ origin: Value) -> [String] {
        if case .undef = origin { return [] }
        guard let numbers = VectorConversion.numbers(origin, count: 2), numbers.allSatisfy(\.isFinite) else {
            return ["Unable to convert import(..., origin=\(origin.echoed)) parameter to vec2"]
        }
        return []
    }

    /// `rotate`: a vector `a` is up to three finite numbers, and ignores a
    /// `v` given beside it; any other `a` is one finite number, about the
    /// axis `v`, which is `undef` or a vec3 reading. The message names
    /// what failed: `a`, `v`, or both.
    static func rotate(a: Value, v: Value) -> [String] {
        let vGiven = v != .undef
        if case .vector(let elements) = a {
            let converted = elements.count <= 3 && elements.allSatisfy { $0.number?.isFinite == true }
            if converted {
                return vGiven ? ["When parameter a is supplied as vector, v is ignored rotate(a=\(a.echoed), v=\(v.echoed))"] : []
            }
            return [vGiven ? "Problem converting rotate(a=\(a.echoed), v=\(v.echoed)) parameter"
                : "Problem converting rotate(a=\(a.echoed)) parameter"]
        }
        let aConverted = a.number?.isFinite == true
        let vConverted = !vGiven || VectorConversion.vec3(v) != nil
        switch (aConverted, vConverted) {
        case (true, true): return []
        case (true, false): return ["Problem converting rotate(..., v=\(v.echoed)) parameter"]
        case (false, true): return ["Problem converting rotate(a=\(a.echoed)) parameter"]
        case (false, false): return ["Problem converting rotate(a=\(a.echoed), v=\(v.echoed)) parameter"]
        }
    }
}
