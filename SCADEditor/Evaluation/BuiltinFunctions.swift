import Foundation

/// OpenSCAD 2026.10.31's built-in functions, each as it behaves there
/// (checked by running it). A function given arguments it doesn't take
/// returns `undef`; OpenSCAD also warns.
nonisolated enum BuiltinFunctions {

    /// Built-ins the editor doesn't evaluate: they need fonts or files, or
    /// OpenSCAD's own random sequence. Each is `undef`, with a warning.
    static let unsupported: Set<String> = ["textmetrics", "fontmetrics", "dxf_dim", "dxf_cross", "rands"]

    /// `version()`, the pinned release.
    static let version: [Double] = [2026, 10, 31]

    static func unsupportedMessage(_ name: String) -> String {
        "SCADEditor doesn't evaluate \(name)(); it is undef here"
    }

    /// The value of the built-in `name` on `arguments`, or `nil` when there is
    /// no such built-in.
    static func call(_ name: String, _ arguments: [Value]) -> Value? {
        if let function = math[name] { return function(arguments) }
        if let function = lists[name] { return function(arguments) }
        if let function = text[name] { return function(arguments) }
        switch name {
        case "is_undef": return .bool(arguments.first == .undef || arguments.isEmpty)
        case "is_bool": return .bool(arguments.first.map { if case .bool = $0 { true } else { false } } ?? false)
        case "is_num": return .bool(arguments.first?.number.map { !$0.isNaN } ?? false)
        case "is_string": return .bool(arguments.first.map { if case .string = $0 { true } else { false } } ?? false)
        case "is_list": return .bool(arguments.first.map { if case .vector = $0 { true } else { false } } ?? false)
        case "is_function": return .bool(arguments.first.map { if case .function = $0 { true } else { false } } ?? false)
        case "is_object": return .bool(false)
        case "version": return .vector(version.map(Value.number))
        case "version_num": return .number(version.reduce(0) { $0 * versionPartScale + $1 })
        case "search": return Search.search(arguments)
        default: return nil
        }
    }

    /// `version_num()` is the version's parts as `yyyymmdd`.
    private static let versionPartScale = 100.0
}
