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

    private(set) var values: [SourceRange: Value] = [:]
    /// The `$` variables set here, by name, for callees to find.
    private(set) var specials: [String: Value] = [:]
    private(set) var functions: [SourceRange: FunctionValue] = [:]

    init(parent: EvaluationFrame?, caller: EvaluationFrame? = nil) {
        self.parent = parent
        self.caller = caller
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

    /// The binding at `range`, here or in an enclosing frame; `nil` if it has
    /// no value yet.
    func value(for range: SourceRange) -> Value? {
        var frame: EvaluationFrame? = self
        while let current = frame {
            if let value = current.values[range] { return value }
            frame = current.parent
        }
        return nil
    }

    func function(for range: SourceRange) -> FunctionValue? {
        var frame: EvaluationFrame? = self
        while let current = frame {
            if let function = current.functions[range] { return function }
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
