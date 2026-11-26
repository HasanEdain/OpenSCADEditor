import Foundation
import Testing
@testable import SCADEditor

/// Idioms real libraries use that hand-written fixtures missed, found by
/// resolving BOSL2 (`LibraryBenchmarkTests`); each case's warnings and
/// values as OpenSCAD 2026.10.31 gave them when run.
@Suite("Library idioms — PI, C-style updates, self-calling let functions")
struct LibraryIdiomTests {

    private func warnings(_ text: String) -> [String] {
        ScopeResolution(Parser.parse(SourceText(text))).warnings().map { "\($0.line): \($0.message)" }
    }

    @Test func piIsBuiltInAndTheOnlyConstant() {
        #expect(warnings("echo(PI);").isEmpty)
        #expect(Evaluate.echoed("PI") == "3.14159")
        #expect(warnings("echo(INF, NAN, E, TAU);") == [
            "1: Ignoring unknown variable \"INF\"", "1: Ignoring unknown variable \"NAN\"",
            "1: Ignoring unknown variable \"E\"", "1: Ignoring unknown variable \"TAU\"",
        ])
    }

    @Test func aUsersOwnPIWins() {
        #expect(Evaluate.echoed("f()", after: "function f() = let(PI = 3) PI;") == "3")
    }

    /// An update assignment sees the ones before it; the element doesn't see
    /// a name only the update assigns, which on the first pass doesn't exist.
    @Test func aCStyleUpdateSeesTheAssignmentsBeforeIt() {
        #expect(warnings("v = [for (i = 0; i < 2; d = i + 1, e = d * 2, i = e) i];").isEmpty)
        #expect(Evaluate.echoed("[for (i = 1; i < 20; d = i + 1, e = d * 2, i = e) i]") == "[1, 4, 10]")
        #expect(warnings("v = [for (i = 0; i < 2; j = i, i = j + 1) [i, j]];") == [
            "1: Ignoring unknown variable \"j\"",
        ])
    }

    @Test func aFunctionLiteralInLetSeesItselfAndItsWholeLet() {
        #expect(warnings("v = let(g = function(n) n <= 0 ? 0 : g(n - 1) + 1) g(3);").isEmpty)
        #expect(Evaluate.echoed("let(g = function(n) n <= 0 ? 0 : g(n - 1) + 1) g(3)") == "3")
        #expect(Evaluate.echoed("let(f = function() h, h = 1) f()") == "1")
        #expect(Evaluate.echoed("let(f = true ? function(n) n <= 0 ? 0 : f(n - 1) + 1 : 0) f(2)") == "2")
    }

    /// Other values in a `let` still bind in order.
    @Test func otherLetValuesStillSeeOnlyEarlierBindings() {
        #expect(warnings("v = let(a = b, b = 1) a;") == ["1: Ignoring unknown variable \"b\""])
    }
}
