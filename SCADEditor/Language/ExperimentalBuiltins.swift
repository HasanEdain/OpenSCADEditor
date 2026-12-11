import Foundation

/// OpenSCAD's built-in functions that exist only while an experimental
/// feature is enabled, with the feature each needs. Checked against
/// OpenSCAD 2026.10.31: with its feature off, each call gives
/// `Experimental builtin function '…' is not enabled` and then
/// `Ignoring unknown function '…'` on its line, each time it runs.
nonisolated enum ExperimentalBuiltins {

    /// `import()` as a function, reading JSON (`Evaluator+Import`).
    static let importName = "import"

    /// Each gated function's name, with the feature it needs.
    static let functions: [String: String] = [
        importName: "import-function",
        "object": "object-function",
        "has_key": "object-function",
    ]

    /// Whether `name` is a built-in function under `features`: always for a
    /// stock one, and for a gated one only when its feature is enabled.
    static func isFunction(_ name: String, enabling features: Set<String>) -> Bool {
        if BuiltinNames.functions.contains(name) { return true }
        return functions[name].map(features.contains) ?? false
    }

    /// Whether `name` is a gated function whose feature isn't in `features`.
    static func isDisabledFunction(_ name: String, enabling features: Set<String>) -> Bool {
        functions[name].map { !features.contains($0) } ?? false
    }
}
