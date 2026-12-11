import Foundation

/// A problem the parser found: OpenSCAD's message for it, where to mark it in
/// the source, and the line OpenSCAD reports it on.
///
/// `line` can lie past the file's last line: OpenSCAD reports an error at the
/// end of a file one line past it, and an unterminated string or comment two
/// lines past it. The editor marks `range`; matching OpenSCAD uses `line`.
nonisolated struct Diagnostic: Hashable, Sendable {

    /// OpenSCAD's three kinds of message, as its output labels them.
    enum Severity: Hashable, Sendable {
        case error, warning, deprecated
    }

    let message: String
    /// The file the message is about, which may not be the document.
    let file: SourceFileID
    let range: SourceRange
    let line: Int
    let severity: Severity
    /// Where the problem is, when that isn't where it is reported: a syntax
    /// error is reported at the token after the failure (`SyntaxTree`).
    let cause: SourceOffset?

    init(message: String, file: SourceFileID, range: SourceRange, line: Int, severity: Severity = .error,
         cause: SourceOffset? = nil) {
        self.message = message
        self.file = file
        self.range = range
        self.line = line
        self.severity = severity
        self.cause = cause
    }

    static let syntaxError = "syntax error"
    static let unterminatedString = "Unterminated string"
    static let unterminatedComment = "Unterminated comment"

    static func unknownVariable(_ name: String) -> String { "Ignoring unknown variable \"\(name)\"" }
    static func unknownModule(_ name: String) -> String { "Ignoring unknown module '\(name)'" }
    static func unknownFunction(_ name: String) -> String { "Ignoring unknown function '\(name)'" }
    /// Before `unknownFunction` or `unknownModule`, for a built-in whose
    /// experimental feature isn't enabled (`ExperimentalBuiltins`); `kind`
    /// is `function` or `module`.
    static func experimentalNotEnabled(_ kind: String, _ name: String) -> String {
        "Experimental builtin \(kind) '\(name)' is not enabled"
    }

    /// `inFile` names the first assignment's file when it, or the
    /// overwrite, isn't in the document.
    static func overwritten(_ name: String, firstLine: Int, inFile file: String? = nil) -> String {
        let place = file.map { "line \(firstLine) of \"\($0)\"" } ?? "line \(firstLine)"
        return "\"\(name)\" was assigned on \(place) but was overwritten"
    }

    static func cantOpenLibrary(_ name: String) -> String { "Can't open library '\(name)'." }
    static func cantFindInclude(_ name: String) -> String { "Can't find include file '\(name)'." }

    static func digitName(_ name: String) -> String {
        "Variable names starting with digits (\"\(name)\") will be removed in future releases."
    }

    static func identifierCannotStart(with scalar: Unicode.Scalar) -> String {
        "Identifier cannot start with U+" + String(format: "%04X", scalar.value)
    }

    /// OpenSCAD's wording when the character directly follows a name.
    static func identifierCannotContain(_ scalar: Unicode.Scalar) -> String {
        "Identifier cannot contain U+" + String(format: "%04X", scalar.value)
    }
}
