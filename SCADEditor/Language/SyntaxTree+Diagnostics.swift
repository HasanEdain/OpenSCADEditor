import Foundation

/// The tree's problems, each placed on the line OpenSCAD 2026.10.31 reports
/// (checked by running it; see ARCHITECTURE → Errors).
///
/// OpenSCAD stops at its first error. Its line is the token it couldn't
/// accept: a syntax error is reported at the next significant token after
/// the point of failure (or one line past the end at the end of the file),
/// and an error the lexer finds in that very token wins over the syntax
/// error. The first diagnostic here is the one OpenSCAD reports; the rest come
/// from our recovery, so the editor can show more than one.
nonisolated extension SyntaxTree {

    var diagnostics: [Diagnostic] {
        let tokens = root.tokens
        let significant = tokens.filter { !$0.kind.isTrivia || $0.kind.isError }
        var found: [SourceOffset: Diagnostic] = [:]

        let failures = syntaxFailures()
        // Errors the lexer found, at their own token; within one skipped
        // stretch (an error node), only the first counts.
        var reportedStretches: Set<SourceOffset> = []
        for (index, token) in tokens.enumerated() where token.kind.isError {
            if let stretch = failures.first(where: { !$0.isEmpty && $0.start <= token.range.start
                                                     && token.range.end <= $0.end }) {
                guard reportedStretches.insert(stretch.start).inserted else { continue }
            }
            found[token.range.start] = lexerDiagnostic(token, afterName: Self.isName(tokens[safe: index - 1]))
        }
        // Syntax errors, at the token after the failure; a lexer error at the
        // same token is kept instead.
        for failure in failures.map(\.start) {
            let next = significant.first { $0.range.start >= failure }
            let anchor = next?.range.start ?? source.end
            guard found[anchor] == nil else { continue }
            let line = next.flatMap { source.position(of: $0.range.start)?.line } ?? source.lineCount + 1
            found[anchor] = Diagnostic(message: Diagnostic.syntaxError, file: source.file,
                                       range: next?.range ?? SourceRange(emptyAt: source.end), line: line, cause: failure)
        }
        return found.sorted { $0.key < $1.key }.map(\.value)
    }

    /// The span of each missing or error node, in source order, not looking
    /// inside an error node (its whole span is one failure).
    private func syntaxFailures() -> [SourceRange] {
        var failures: [SourceRange] = []
        func visit(_ node: SyntaxNode) {
            if node.kind == .error || (node.isMissing && node.kind != .sourceFile) {
                failures.append(node.range)
                return
            }
            node.nodes.forEach(visit)
        }
        visit(root)
        return failures
    }

    /// Whether `token` is a name, so a character straight after it is "in" it.
    private static func isName(_ token: Token?) -> Bool {
        token?.kind == .identifier || token?.kind == .specialVariable
    }

    /// A character OpenSCAD can't read: "cannot contain" straight after a
    /// name, "cannot start with" anywhere else.
    private func lexerDiagnostic(_ token: Token, afterName: Bool) -> Diagnostic {
        switch token.kind {
        case .unterminatedString:
            return Diagnostic(message: Diagnostic.unterminatedString, file: source.file, range: token.range, line: source.lineCount + 2)
        case .unterminatedComment:
            return Diagnostic(message: Diagnostic.unterminatedComment, file: source.file, range: token.range, line: source.lineCount + 2)
        default:
            let line = source.position(of: token.range.start)?.line ?? source.lineCount
            let scalar = source.string(in: token.range).unicodeScalars.first
            let message = scalar.map { scalar -> String in
                if scalar.isASCII { return Diagnostic.syntaxError }
                return afterName ? Diagnostic.identifierCannotContain(scalar) : Diagnostic.identifierCannotStart(with: scalar)
            }
            return Diagnostic(message: message ?? Diagnostic.syntaxError, file: source.file, range: token.range, line: line)
        }
    }
}
