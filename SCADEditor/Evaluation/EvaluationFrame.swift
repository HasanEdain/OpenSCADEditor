import Foundation

/// One scope while it runs: the values of the bindings it holds, found by
/// the range of the binding's name, as scope resolution identifies them.
///
/// A reference type because a function value keeps its frame (so a
/// recursive function sees itself) and a frame is filled in as its scope
/// runs. It lives only inside one evaluation.
nonisolated final class EvaluationFrame {

    /// The frame this scope sits in, which its lexical lookups continue to.
    let parent: EvaluationFrame?
    /// For a function's or module's frame, the frame it was called from,
    /// which `$` lookups continue to. `nil` for every other frame.
    let caller: EvaluationFrame?
    /// For a module's frame, the call it is running for, whose children its
    /// `children()` runs; `nil` for every other frame.
    let invocation: ModuleInvocation?

    private(set) var values: [SourceRange: Value] = [:]
    /// The `$` variables set here, by name, for callees to find.
    private(set) var specials: [String: Value] = [:]
    private(set) var functions: [SourceRange: FunctionValue] = [:]
    private(set) var modules: [SourceRange: ModuleValue] = [:]

    init(parent: EvaluationFrame?, caller: EvaluationFrame? = nil, invocation: ModuleInvocation? = nil) {
        self.parent = parent
        self.caller = caller
        self.invocation = invocation
    }

    /// Sets the binding whose name is `name` at `range`.
    func set(_ value: Value, for range: SourceRange, name: String) {
        values[range] = value
        if name.hasPrefix("$") { specials[name] = value }
    }

    /// Sets a `$` variable passed as a named argument, which has no binding.
    func setSpecial(_ value: Value, name: String) {
        specials[name] = value
    }

    func define(_ function: FunctionValue, for range: SourceRange) {
        functions[range] = function
    }

    func define(_ module: ModuleValue, for range: SourceRange) {
        modules[range] = module
    }

    /// The binding at `range`, here or in an enclosing frame; `nil` if it has
    /// no value yet.
    func value(for range: SourceRange) -> Value? {
        lexical { $0.values[range] }
    }

    func function(for range: SourceRange) -> FunctionValue? {
        lexical { $0.functions[range] }
    }

    func module(for range: SourceRange) -> ModuleValue? {
        lexical { $0.modules[range] }
    }

    /// The module call whose body this frame is in, for `children()`.
    var enclosingInvocation: ModuleInvocation? {
        lexical(\.invocation)
    }

    /// The first answer `find` gives, here or in an enclosing frame.
    private func lexical<T>(_ find: (EvaluationFrame) -> T?) -> T? {
        var frame: EvaluationFrame? = self
        while let current = frame {
            if let found = find(current) { return found }
            frame = current.parent
        }
        return nil
    }

    /// A `$` variable by name: in this call's frames, then its caller's, out
    /// to the top level. `nil` when nothing sets it.
    func special(_ name: String) -> Value? {
        var frame: EvaluationFrame? = self
        while let current = frame {
            if let value = current.specials[name] { return value }
            frame = current.caller ?? current.parent
        }
        return nil
    }
}
