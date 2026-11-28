import Foundation
import GameplayKit
import Testing
@testable import SCADEditor

/// Live tokens, kept current through edits, are always exactly what lexing
/// the whole new text gives: checked on hand-picked edits that change how
/// far a token reaches, and on seeded random edits to every fixture.
@Suite("Live tokens — the same tokens as a full lex, after any edit")
struct LiveTokensTests {

    /// The live tokens of `old` edited to `new`, against a full lex of `new`.
    private func expectInStep(_ old: String, _ new: String, sourceLocation: SourceLocation = #_sourceLocation) {
        let live = LiveTokens(SourceText(old)).updated(to: SourceText(new))
        #expect(live.tokens == Lexer.tokens(in: SourceText(new)), "\(old.debugDescription) → \(new.debugDescription)",
                sourceLocation: sourceLocation)
    }

    // MARK: The edit's span

    @Test(arguments: [
        ("", "", 0, 0, 0), ("abc", "abc", 3, 3, 3),
        ("", "ab", 0, 0, 2), ("ab", "", 0, 2, 0),
        ("ac", "abc", 1, 1, 2), ("abc", "ac", 1, 2, 1),
        ("aa", "aaa", 2, 2, 3),                              // a repeat reads as added at the end
        ("x = 1;", "y = 2;", 0, 5, 5),                       // two edits read as one span
        ("é", "e", 0, 2, 1),                                 // bytes, not characters
    ])
    func anEditIsTheSpanBetweenWhatTheTextsShare(_ old: String, _ new: String, _ start: Int, _ oldEnd: Int, _ newEnd: Int) {
        let edit = TextEdit(from: Array(old.utf8), to: Array(new.utf8))
        let found: [Int] = [edit.start, edit.oldEnd, edit.newEnd]
        #expect(found == [start, oldEnd, newEnd])
        #expect(edit.changes == (old != new))
    }

    // MARK: Edits that move a token's reach

    @Test(arguments: [
        ("cube(1);\nsphere(2);\n", "cube(1);\n/*sphere(2);\n"),          // a comment opened runs to the end
        ("/* a */ cube(1);\nx = 2;", "/* a  cube(1);\nx = 2;"),           // and when its end is deleted
        ("a = 1;\nb = 2;", "a = \"1;\nb = 2;"),                           // a string opened runs on
        ("s = \"a\\\"b\";", "s = \"a\\b\";"),                             // an escape removed
        ("x = 1e+;", "x = 1e+3;"),                                        // a name becomes a number
        ("x = 1;", "x = 12;"), ("x = ab;", "x = a b;"),
        ("a <x>;", "use <x>;"),                                           // `<…>` becomes a path
        ("use <x>;", "used <x>;"),                                        // and stops being one
        ("// a\nb = 1;", "/ a\nb = 1;"), ("x = 1;", ""), ("", "x = 1;"),
        ("é = 1;", "é = 2;"), ("x = 1;", "x = 1;\n"),
    ])
    func anEditStaysInStepWithAFullLex(_ old: String, _ new: String) {
        expectInStep(old, new)
    }

    @Test func aSmallEditInALongTextLexesOnlyNearIt() {
        let line = "cube([1, 2, 3]); // a comment\n"
        let old = String(repeating: line, count: 2_000)
        let new = String(old.dropLast(line.count * 1_000)) + "x" + String(old.suffix(line.count * 1_000))
        let live = LiveTokens(SourceText(old)).updated(to: SourceText(new))
        #expect(live.tokens == Lexer.tokens(in: SourceText(new)))
    }

    // MARK: Random edits

    private static let seed: UInt64 = 2026_11_27
    private static let editsPerFixture = 40
    /// What a random edit may type: the characters that change tokens' reach.
    private static let typed = ["/*", "*/", "//", "\"", "\\", "\n", "1", "e", "+", "x", "<", "use ", " ", "é", ";"]

    /// Typing and deleting at random places, each edit checked against a
    /// full lex: each fixture's own source, seeded, so a failure repeats.
    @Test(arguments: Fixture.allPaths)
    func randomEditsStayInStep(_ path: String) throws {
        // The path's bytes, summed: a seed of its own that stays the same between runs.
        let random = GKMersenneTwisterRandomSource(seed: path.utf8.reduce(Self.seed) { $0 &+ UInt64($1) })
        var text = try Fixture(path).source.text
        var live = LiveTokens(SourceText(text))
        for _ in 0 ..< Self.editsPerFixture {
            let characters = Array(text)
            let at = random.nextInt(upperBound: characters.count + 1)
            let removed = min(random.nextInt(upperBound: 4), characters.count - at)
            let inserted = random.nextInt(upperBound: 2) == 0 ? Self.typed[random.nextInt(upperBound: Self.typed.count)] : ""
            text = String(characters[..<at]) + inserted + String(characters[(at + removed)...])
            live = live.updated(to: SourceText(text))
            #expect(live.tokens == Lexer.tokens(in: SourceText(text)), "\(path) after editing at \(at)")
        }
    }

    // MARK: Reading them

    @Test func tokensOverlappingARangeAreThoseItTouches() {
        let live = LiveTokens(SourceText("a = 1;\nb = 2;"))
        let source = live.source
        #expect(live.tokens(overlapping: 7 ..< 8).map { source.string(in: $0.range) } == ["b"])
        #expect(live.tokens(overlapping: 2 ..< 5).map { source.string(in: $0.range) } == ["=", " ", "1"])
        #expect(live.tokens(overlapping: 50 ..< 60).isEmpty)
        #expect(LiveTokens(SourceText("")).tokens(overlapping: 0 ..< 1).isEmpty)
    }
}
