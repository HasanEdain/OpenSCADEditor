import Foundation

/// OpenSCAD 2026.10.31 warns `Undefined escape sequence` for each escape in
/// a string literal that names nothing (`\q`, `\x80`), when it reads the
/// file, so in all code, on the literal's line.
nonisolated extension SyntaxTree {

    static let undefinedEscape = "Undefined escape sequence"

    /// Only a string with a backslash can hold an escape, so only those are read.
    var escapeWarnings: [Diagnostic] {
        var warnings: [Diagnostic] = []
        root.forEachToken { token in
            guard token.kind == .string,
                  source.bytes[token.range.start.utf8 ..< token.range.end.utf8].contains(Byte.backslash) else { return }
            let count = StringLiteral.read(source.string(in: token.range)).undefinedEscapes
            guard count > 0, let line = source.position(of: token.range.start)?.line else { return }
            warnings += Array(repeating: Diagnostic(message: Self.undefinedEscape, file: source.file, range: token.range,
                                                    line: line, severity: .warning), count: count)
        }
        return warnings
    }
}
