import Foundation

/// OpenSCAD 2026.10.31's built-in functions, each as it behaves there
/// (checked by running it). A function given arguments it doesn't take
/// warns as OpenSCAD does and returns `undef`.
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
    static func call(_ name: String, _ arguments: [Value], warn: @escaping Warn) -> Value? {
        let call = BuiltinCall(name: name, arguments: arguments, warn: warn)
        if let function = math[name] ?? lists[name] ?? text[name] ?? types[name] { return function(call) }
        switch name {
        case "version": return .vector(version.map(Value.number))
        // With arguments, OpenSCAD's `version_num` is `undef`, silently.
        case "version_num": return arguments.isEmpty ? .number(version.reduce(0) { $0 * versionPartScale + $1 }) : .undef
        case "search": return Search.search(call)
        default: return nil
        }
    }

    /// The `is_` tests: exactly one argument, and its type.
    private static let types: [String: (BuiltinCall) -> Value] = [
        "is_undef": test { $0 == .undef },
        "is_bool": test { if case .bool = $0 { true } else { false } },
        "is_num": test { $0.number.map { !$0.isNaN } ?? false },
        "is_string": test { if case .string = $0 { true } else { false } },
        "is_list": test { if case .vector = $0 { true } else { false } },
        "is_function": test { if case .function = $0 { true } else { false } },
        "is_object": test { if case .object = $0 { true } else { false } },
    ]

    private static func test(_ isMatch: @escaping (Value) -> Bool) -> (BuiltinCall) -> Value {
        { call in
            guard call.expect(1), let value = call.arguments.first else { return .undef }
            return .bool(isMatch(value))
        }
    }

    /// `version_num()` is the version's parts as `yyyymmdd`.
    private static let versionPartScale = 100.0
}
