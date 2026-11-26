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
        if name == BuiltinNames.parentModuleFunction { return parentModule(positional.first) }
        return BuiltinFunctions.call(name, positional) ?? .undef
    }

    /// `parent_module(n)`: the name of the user-defined module `n` calls out
    /// from the innermost (0, the default); `undef` past the outermost.
    private func parentModule(_ argument: Value?) -> Value {
        let depth = argument.map { $0.number.flatMap(Value.integer).flatMap { Int(exactly: $0) } } ?? 0
        guard let depth, depth >= 0 else { return .undef }
        return moduleStack[safe: moduleStack.count - 1 - depth].map(Value.string) ?? .undef
    }
}
