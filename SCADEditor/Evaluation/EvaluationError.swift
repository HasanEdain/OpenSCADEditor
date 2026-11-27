import Foundation

/// An error that stops evaluation, as OpenSCAD stops at its first: a failed
/// assert, too deep a recursion, a loop past its limit.
nonisolated struct EvaluationError: Error {
    let message: String
    /// What to mark: the assert, or the call or loop that went too far.
    let range: SourceRange
    /// The file `range` is in, set as the error leaves that file's code
    /// (`Evaluator.inSource`); `nil` until then.
    var file: SourceFileID?

    static func assertionFailed(_ condition: String, message: String?) -> String {
        "Assertion '\(condition)' failed" + (message.map { ": " + $0 } ?? "")
    }

    static func recursion(_ name: String) -> String {
        "Recursion detected calling function '\(name)'"
    }

    static func moduleRecursion(_ name: String) -> String {
        "Recursion detected calling module '\(name)'"
    }

    static let loopLimit = "For loop counter exceeded limit"
}
