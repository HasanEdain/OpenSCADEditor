import Foundation

/// A problem the parser found: OpenSCAD's message for it, where to mark it in
/// the source, and the line OpenSCAD reports it on.
///
/// `line` can lie past the file's last line: OpenSCAD reports an error at the
/// end of a file one line past it, and an unterminated string or comment two
/// lines past it. The editor marks `range`; matching OpenSCAD uses `line`.
nonisolated struct Diagnostic: Hashable, Sendable {
    let message: String
    let range: SourceRange
    let line: Int

    static let syntaxError = "syntax error"
    static let unterminatedString = "Unterminated string"
    static let unterminatedComment = "Unterminated comment"

    static func identifierCannotStart(with scalar: Unicode.Scalar) -> String {
        "Identifier cannot start with U+" + String(format: "%04X", scalar.value)
    }
}
