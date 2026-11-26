import Foundation
import Testing
@testable import SCADEditor

@Suite("Diagnostics — errors on the line OpenSCAD reports")
struct DiagnosticTests {

    private func diagnostics(_ text: String) -> [Diagnostic] {
        Parser.parse(SourceText(text)).diagnostics
    }

    /// Each answer is OpenSCAD 2026.10.31's first error for the text: its
    /// message and line, from running it.
    @Test(arguments: [
        ("x = 1\ncube(x);\n", Diagnostic.syntaxError, 2),
        ("x = 1", Diagnostic.syntaxError, 2),
        ("x = 1\n", Diagnostic.syntaxError, 3),
        ("x = 1\n\n\n", Diagnostic.syntaxError, 5),
        ("cube(1\n\n", Diagnostic.syntaxError, 4),
        ("x = ;", Diagnostic.syntaxError, 1),
        ("\n\nx = (1 + ;\n", Diagnostic.syntaxError, 3),
        ("}", Diagnostic.syntaxError, 1),
        ("x = 1; ; ; }", Diagnostic.syntaxError, 1),
        ("module m( {}", Diagnostic.syntaxError, 1),
        ("x = 1 /* c\n\n */ y = 2;", Diagnostic.syntaxError, 3),
        ("x = 1 @ 2;", Diagnostic.syntaxError, 1),
        ("x = `a`;", Diagnostic.syntaxError, 1),
        ("x = 1;\n\\", Diagnostic.syntaxError, 2),
        ("a = 1;\nb = 2;\n\"open", Diagnostic.unterminatedString, 5),
        ("a = 1;\nb = 2;\n\"open\n", Diagnostic.unterminatedString, 6),
        ("x = 1;\ny = 2\n\"open", Diagnostic.unterminatedString, 5),
        ("\"a\\", Diagnostic.unterminatedString, 3),
        ("a = 1;\n/* open", Diagnostic.unterminatedComment, 4),
        ("a = 1;\n/* open\n\n", Diagnostic.unterminatedComment, 6),
        ("😀 = 1;", "Identifier cannot start with U+1F600", 1),
        ("a = 1;\n\n😀 = 1;", "Identifier cannot start with U+1F600", 3),
        ("x = 1 ° 2;", "Identifier cannot start with U+00B0", 1),
        ("x = \"a\" 😀;", "Identifier cannot start with U+1F600", 1),
    ])
    func reportsTheFirstErrorAsOpenSCADDoes(_ text: String, _ message: String, _ line: Int) throws {
        let first = try #require(diagnostics(text).first, "\(text)")
        #expect(first.message == message, "\(text)")
        #expect(first.line == line, "\(text)")
    }

    @Test func aCleanFileHasNoDiagnostics() {
        #expect(diagnostics("").isEmpty)
        #expect(diagnostics("x = 1;\ncube(x);\n").isEmpty)
    }

    @Test func aRunOfBadTokensIsOneProblem() {
        let found = diagnostics("@ @ @ cube(1);")
        #expect(found.count == 1)
        #expect(found.first?.line == 1)
    }

    @Test func parsingContinuesAfterAnError() {
        // The missing `;` is OpenSCAD's error; the parser recovers and finds
        // the second problem too.
        let found = diagnostics("x = 1\ncube(x);\ny = ;\n")
        #expect(found.map(\.line) == [2, 3])
        #expect(Parser.parse(SourceText("x = 1\ncube(x);\ny = ;\n")).isLossless)
    }

    /// The fixtures: SyntaxError's one problem is on the line it marks
    /// `// expect: ERROR`; every other fixture has none.
    @Test func matchesTheFixtures() throws {
        let fixtures = URL(filePath: #filePath).deletingLastPathComponent().deletingLastPathComponent()
            .appending(path: "Fixtures")
        let files = try #require(FileManager.default.enumerator(at: fixtures, includingPropertiesForKeys: nil))
            .compactMap { $0 as? URL }.filter { $0.pathExtension == "scad" }
        for file in files {
            let text = try String(contentsOf: file, encoding: .utf8)
            let found = Parser.parse(SourceText(text)).diagnostics
            if file.lastPathComponent == "SyntaxError.scad" {
                let marked = text.split(separator: "\n", omittingEmptySubsequences: false).enumerated()
                    .filter { $0.element.contains("// expect: ERROR") }.map { $0.offset + 1 }
                #expect(found.map(\.line) == marked)
                #expect(found.map(\.message) == [Diagnostic.syntaxError])
            } else {
                #expect(found.isEmpty, "\(file.lastPathComponent): \(found)")
            }
        }
    }
}
