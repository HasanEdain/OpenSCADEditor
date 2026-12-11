import Foundation

/// How OpenSCAD 2026.10.31 writes values (checked by running it).
nonisolated extension Value {

    /// As `echo` and messages write it: a string in quotes, not escaped.
    var echoed: String {
        switch self {
        case .undef: "undef"
        case .bool(let value): value ? "true" : "false"
        case .number(let value): NumberFormat.string(value)
        case .string(let text): "\"" + text + "\""
        case .vector(let elements): "[" + elements.map(\.echoed).joined(separator: ", ") + "]"
        case .range(let range):
            "[\(NumberFormat.string(range.begin)) : \(NumberFormat.string(range.step)) : \(NumberFormat.string(range.end))]"
        case .function(let function): ExpressionPrinter(source: function.source).string(function.node)
        case .object(let object): object.echoed
        }
    }

    /// As `str` writes it: a string as itself, everything else as `echo`
    /// writes it (so a string inside a vector is still quoted).
    var text: String {
        if case .string(let text) = self { return text }
        return echoed
    }
}
