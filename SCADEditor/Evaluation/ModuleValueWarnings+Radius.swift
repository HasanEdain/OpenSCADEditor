import Foundation

/// A radius beside a diameter, and `offset`'s `r` beside `delta`. A
/// parameter counts as given only when it is a number, `nan` and `inf`
/// among them: anything else is ignored without a word.
nonisolated extension ModuleValueWarnings {

    /// `circle`'s and `sphere`'s `r` beside `d`.
    static func radius(_ value: Lookup) -> [String] {
        pair(value, "r", "d")
    }

    /// `cylinder`: each radius beside its diameter, then one more warning
    /// when `r` or `d` is given beside any end's own.
    static func cylinder(_ value: Lookup) -> [String] {
        let pairs = pair(value, "r", "d") + pair(value, "r1", "d1") + pair(value, "r2", "d2")
        let both = ["r", "d"].contains { given(value($0)) }
        let end = ["r1", "r2", "d1", "d2"].contains { given(value($0)) }
        return pairs + (both && end ? ["Cylinder parameters ambiguous"] : [])
    }

    /// `offset`: `r` wins over `delta`.
    static func offset(_ value: Lookup) -> [String] {
        given(value("r")) && given(value("delta")) ? ["Ignoring \"delta\" argument as \"r\" is defined too."] : []
    }

    private static func pair(_ value: Lookup, _ radius: String, _ diameter: String) -> [String] {
        guard given(value(radius)), given(value(diameter)) else { return [] }
        return ["Ignoring radius variable \"\(radius)\" as diameter \"\(diameter)\" is defined too."]
    }

    private static func given(_ value: Value) -> Bool {
        value.number != nil
    }
}
