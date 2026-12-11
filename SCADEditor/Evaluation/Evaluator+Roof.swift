import Foundation

/// `roof()`, under `roof`, as OpenSCAD 2026.10.31 gives it (checked by
/// running it): a built-in module whose parameters are `method` and
/// `convexity` (`BuiltinModuleParameters.roof`). Its one message of its
/// own is for a `method` other than `"voronoi"` or `"straight"`; `undef`,
/// as when it is left out, is silently `"voronoi"`.
nonisolated extension Evaluator {

    static let roofMethods: Set<String> = ["voronoi", "straight"]

    /// Warns of an unknown `method`, written as OpenSCAD writes it: a
    /// string as its text, unquoted, anything else as `echo` prints it.
    func warnAboutRoofMethod(_ method: Value, at range: SourceRange) {
        let shown: String
        switch method {
        case .undef: return
        case .string(let text):
            guard !Self.roofMethods.contains(text) else { return }
            shown = text
        default:
            shown = method.echoed
        }
        warn("Unknown roof method '\(shown)'. Using 'voronoi'.", at: range)
    }
}
