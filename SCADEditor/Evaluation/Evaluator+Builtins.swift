import Foundation

nonisolated extension Evaluator {

    /// A call of a name no definition in the file supplies: a built-in, or
    /// `undef`. A built-in takes its arguments by position; a named argument
    /// is evaluated but not passed.
    func builtin(_ name: String, _ list: SyntaxNode?, in frame: EvaluationFrame, at range: SourceRange) throws -> Value {
        let (positional, _) = try arguments(list, in: frame)
        if BuiltinFunctions.unsupported.contains(name) {
            warn(BuiltinFunctions.unsupportedMessage(name), at: range)
            return .undef
        }
        return BuiltinFunctions.call(name, positional) ?? .undef
    }
}
