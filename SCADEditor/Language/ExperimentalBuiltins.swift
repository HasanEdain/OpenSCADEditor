import Foundation

/// OpenSCAD's built-in functions and modules that exist only while an
/// experimental feature is enabled, with the feature each needs. Checked
/// against OpenSCAD 2026.10.31: with its feature off, each call gives
/// `Experimental builtin function '…' is not enabled` (or `module`) and then
/// `Ignoring unknown function '…'` (or `module`) on its line, each time it
/// runs.
nonisolated enum ExperimentalBuiltins {

    /// `import()` as a function, reading JSON (`Evaluator+Import`).
    static let importName = "import"

    /// Each gated function's name, with the feature it needs.
    static let functions: [String: String] = [
        importName: "import-function",
        "object": "object-function",
        "has_key": "object-function",
    ]

    /// `roof()`, a module under `roof` (`Evaluator+Roof`).
    static let roofName = "roof"

    /// Each gated module's name, with the feature it needs.
    static let modules: [String: String] = [roofName: "roof"]

    /// The gated modules that take children, as the stock ones in
    /// `BuiltinNames.modulesTakingChildren` do (`BuiltinChildrenTests`).
    static let modulesTakingChildren: Set<String> = [roofName]

    /// The gated modules `features` enable.
    static func enabledModules(_ features: Set<String>) -> Set<String> {
        Set(modules.filter { features.contains($0.value) }.keys)
    }

    /// The gated functions `features` enable.
    static func enabledFunctions(_ features: Set<String>) -> Set<String> {
        Set(functions.filter { features.contains($0.value) }.keys)
    }

    /// Whether `name` is a built-in module under `features`: always for a
    /// stock one, and for a gated one only when its feature is enabled.
    static func isModule(_ name: String, enabling features: Set<String>) -> Bool {
        if BuiltinNames.modules.contains(name) { return true }
        return modules[name].map(features.contains) ?? false
    }

    /// Whether `name` is a gated module whose feature isn't in `features`.
    static func isDisabledModule(_ name: String, enabling features: Set<String>) -> Bool {
        modules[name].map { !features.contains($0) } ?? false
    }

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
