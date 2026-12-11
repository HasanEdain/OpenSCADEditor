import Foundation

nonisolated extension Evaluator {

    /// A call of a name no definition in the file supplies: a built-in, or
    /// `undef`. A built-in takes every argument by position, in the order
    /// written, its name ignored, as OpenSCAD 2026.10.31 does (checked by
    /// running it: `pow(exp=3, base=2)` is 9). `import()` alone reads names.
    func builtin(_ name: String, _ list: SyntaxNode?, in frame: EvaluationFrame, at range: SourceRange) throws -> Value {
        // A used file's call isn't among the document's unknowns, so a gated
        // built-in is checked here too: undef, as any unknown there is.
        if ExperimentalBuiltins.isDisabledFunction(name, enabling: features) { return .undef }
        if name == ExperimentalBuiltins.importName { return try importFile(list, in: frame, at: range) }
        if ObjectFunctions.names.contains(name) {
            return ObjectFunctions.call(name, try orderedArguments(list, in: frame)) { self.warn($0, at: range) }
        }
        let positional = try orderedArguments(list, in: frame).map(\.value)
        if BuiltinFunctions.unsupported.contains(name) {
            warn(BuiltinFunctions.unsupportedMessage(name), at: range)
            return .undef
        }
        let warnHere: Warn = { message in self.warn(message, at: range) }
        if name == BuiltinNames.parentModuleFunction {
            return parentModule(BuiltinCall(name: name, arguments: positional, warn: warnHere))
        }
        return BuiltinFunctions.call(name, positional, warn: warnHere) ?? .undef
    }

    /// `parent_module(n)`: the name of the user-defined module `n` calls out
    /// from the innermost (0); `undef`, with OpenSCAD's message, below 0 or
    /// past the outermost. With no `n` it is 1, the module that called this
    /// one, as OpenSCAD 2026.10.31 has it (checked by running it).
    static let parentModuleDefaultDepth = 1

    private func parentModule(_ call: BuiltinCall) -> Value {
        guard call.expect(0 ... 1, saying: "1") else { return .undef }
        var depth = Self.parentModuleDefaultDepth
        if !call.arguments.isEmpty {
            guard let number = call.number(0) else { return .undef }
            guard let whole = Value.integer(number).flatMap({ Int(exactly: $0) }) else { return .undef }
            depth = whole
        }
        guard depth >= 0 else {
            call.warn("Negative parent module index (\(depth)) not allowed")
            return .undef
        }
        guard let name = moduleStack[safe: moduleStack.count - 1 - depth] else {
            call.warn("Parent module index (\(depth)) greater than the number of modules on the stack")
            return .undef
        }
        return .string(name)
    }
}
