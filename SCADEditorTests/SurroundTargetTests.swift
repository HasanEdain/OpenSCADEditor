import Foundation
import Testing
@testable import SCADEditor

/// What Surround With… wraps: the statement holding the first opener after
/// the caret, or a selected run; refused where the opener has no partner,
/// the statement isn't finished, or it defines a name.
@Suite("Surround With — what the caret or selection wraps")
struct SurroundTargetTests {

    /// The source of `marked` with its marks removed, and the range they
    /// mark: `|` a caret, `⟨…⟩` a selection.
    static func find(_ marked: String) -> (String, Result<SurroundTarget, SurroundRefusal>) {
        var text = "", start = 0, end = 0
        for character in marked {
            switch character {
            case "|": start = text.utf8.count; end = start
            case "⟨": start = text.utf8.count
            case "⟩": end = text.utf8.count
            default: text.append(character)
            }
        }
        let range = SourceRange(start: SourceOffset(utf8: start), end: SourceOffset(utf8: end))
            ?? SourceRange(emptyAt: SourceOffset(utf8: 0))
        return (text, SurroundTarget.find(range, in: ScopeResolution(Parser.parse(SourceText(text)))))
    }

    /// The text wrapped, or the refusal.
    static func wrapped(_ marked: String) -> Result<String, SurroundRefusal> {
        let (text, found) = find(marked)
        return found.map { SourceText(text).string(in: $0.range) }
    }

    @Test func theCaretBeforeAStatementWrapsIt() {
        #expect(Self.wrapped("|cube(10);\nsphere(1);") == .success("cube(10);"))
    }

    @Test func theFirstOpenerAfterTheCaretChoosesTheStatement() {
        #expect(Self.wrapped("cu|be(10);") == .success("cube(10);"))
        #expect(Self.wrapped("|translate([1, 0, 0]) cube(1);") == .success("translate([1, 0, 0]) cube(1);"))
        #expect(Self.wrapped("translate([1, 0, 0]) |cube(1);") == .success("cube(1);"))
    }

    @Test func itLooksAcrossLinesAndPastStringsAndComments() {
        #expect(Self.wrapped("a = 1;| // (\n/* [ */ s = \"{\"; cube(1);") == .success("cube(1);"))
        #expect(Self.wrapped("|// (\n\ncube(1);") == .success("cube(1);"))
    }

    @Test func aCallsBraceIsTheCallsOwnText() {
        #expect(Self.wrapped("union() |{ cube(1); }") == .success("union() { cube(1); }"))
        #expect(Self.wrapped("if (a) cube(1); else |{ sphere(1); }") == .success("if (a) cube(1); else { sphere(1); }"))
    }

    @Test func aBareBlockIsItsOwnStatement() {
        #expect(Self.wrapped("union() { |{ cube(1); } }") == .success("{ cube(1); }"))
        #expect(Self.wrapped("|{ cube(1); }") == .success("{ cube(1); }"))
    }

    @Test func aStatementPastTheCaretsOwnIsFound() {
        #expect(Self.wrapped("a = 1; |b = 2; cube(10);") == .success("cube(10);"))
    }

    @Test func refusals() {
        #expect(Self.wrapped("cube(1);|") == .failure(.noOpener))
        #expect(Self.wrapped("|cube(1;") == .failure(.unbalanced))
        #expect(Self.wrapped("|cube(1)") == .failure(.notClosed))
        #expect(Self.wrapped("|x = [1, 2];") == .failure(.definesName))
        #expect(Self.wrapped("|module m() { cube(1); }") == .failure(.definesName))
        #expect(Self.wrapped("⟨x = 1; cube(x);⟩") == .failure(.definesName))
        #expect(Self.wrapped("⟨cube(1); sph⟩ere(1);") == .failure(.notWhole))
        #expect(Self.wrapped("⟨1 + 2⟩") == .failure(.notWhole))
    }

    @Test func aSelectedRunIsWrappedWhole() {
        #expect(Self.wrapped("⟨cube(1);\nsphere(1);⟩") == .success("cube(1);\nsphere(1);"))
        #expect(Self.wrapped("union() { ⟨cube(1); sphere(1);⟩ }") == .success("cube(1); sphere(1);"))
    }
}
