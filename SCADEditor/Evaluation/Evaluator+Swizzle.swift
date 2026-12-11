import Foundation

/// A member of a vector, as OpenSCAD 2026.10.31 reads it (checked by
/// running it, `Spikes/ExperimentalFeatures.md`). Stock, only `x`, `y` and
/// `z` name elements. Under `vector-swizzle`, `w` and the colour letters
/// `r g b a` do too, and two to four letters from one set make a vector,
/// a letter past the end an `undef` element. Anything else is `undef`,
/// without a word.
nonisolated extension Evaluator {

    static let swizzleFeature = "vector-swizzle"
    /// The letters naming a vector's elements without the feature.
    static let stockLetters: [Character] = ["x", "y", "z"]
    /// The two sets of letters under the feature; a swizzle keeps to one.
    static let swizzleSets: [[Character]] = [["x", "y", "z", "w"], ["r", "g", "b", "a"]]
    /// The most letters a swizzle takes.
    static let longestSwizzle = 4

    /// `value.name`: an object's member, or a vector's element or elements.
    static func member(_ value: Value, _ name: String, swizzle: Bool) -> Value {
        if case .object(let object) = value { return object[name] ?? .undef }
        guard case .vector(let elements) = value else { return .undef }
        guard swizzle else {
            guard name.count == 1, let letter = name.first, let offset = stockLetters.firstIndex(of: letter) else {
                return .undef
            }
            return elements[safe: offset] ?? .undef
        }
        guard (1...longestSwizzle).contains(name.count),
              let set = swizzleSets.first(where: { set in name.allSatisfy(set.contains) }) else { return .undef }
        let picked = name.compactMap(set.firstIndex(of:)).map { elements[safe: $0] ?? .undef }
        if picked.count == 1, let only = picked.first { return only }
        return .vector(picked)
    }
}
