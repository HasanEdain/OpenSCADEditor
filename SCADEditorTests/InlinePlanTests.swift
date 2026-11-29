import Foundation
import Testing
@testable import SCADEditor

/// Inlining a variable: its uses take its value, parenthesized only where
/// precedence needs it, its assignment goes, and what can't be inlined is refused.
@Suite("Inline — a variable's value in place of its uses")
struct InlinePlanTests {

    /// The plan inlining the variable at the first `at` (its first character) in `text`.
    private func inline(_ text: String, at name: String, after: String = "") throws -> Result<InlinePlan, InlineRefusal> {
        let source = SourceText(text)
        let from = after.isEmpty ? text.startIndex : try #require(text.range(of: after)).upperBound
        let found = try #require(text.range(of: name, range: from ..< text.endIndex))
        let offset = SourceOffset(utf8: text.utf8.distance(from: text.startIndex, to: found.lowerBound))
        return InlinePlan.make(at: offset, in: ScopeResolution(Parser.parse(source)), source: source)
    }

    private func inlined(_ text: String, at name: String, after: String = "") throws -> String {
        try inline(text, at: name, after: after).get().applied(to: SourceText(text))
    }

    @Test func theTargetFixtureTakesItsValue() throws {
        let text = try String(contentsOf: Fixture.folder.appending(path: "Refactoring/InlineTarget.scad"), encoding: .utf8)
        let result = try inlined(text, at: "radius = 4")
        #expect(result.contains("sphere(4, $fn = 24);"))
        #expect(!result.contains("radius ="))
    }

    @Test func parenthesesOnlyWherePrecedenceNeedsThem() throws {
        #expect(try inlined("a = 1;\nw = a + 1;\nx = w * 2;\ncube(w);\necho(x);\n", at: "w =")
            == "a = 1;\nx = (a + 1) * 2;\ncube(a + 1);\necho(x);\n")
        // Left to right: the right side of a same-level operator needs them, the left doesn't.
        #expect(try inlined("w = 5 - 3;\necho(9 - w, w - 1);\n", at: "w =") == "echo(9 - (5 - 3), 5 - 3 - 1);\n")
        #expect(try inlined("w = 2 + 3;\necho(-w);\n", at: "w =") == "echo(-(2 + 3));\n")
        #expect(try inlined("w = 2 ^ 3;\necho(-w);\n", at: "w =") == "echo(-2 ^ 3);\n")              // ^ binds tighter
        #expect(try inlined("w = -2;\necho(w ^ 2, 2 ^ w);\n", at: "w =") == "echo((-2) ^ 2, 2 ^ -2);\n")
        #expect(try inlined("w = 1 + 1;\necho(w[0], [1, 2][w]);\n", at: "w =") == "echo((1 + 1)[0], [1, 2][1 + 1]);\n")
        #expect(try inlined("w = true ? 1 : 2;\necho(w, w + 1);\n", at: "w =") == "echo(true ? 1 : 2, (true ? 1 : 2) + 1);\n")
    }

    @Test func aLetInTheValueKeepsItsOwnNames() throws {
        #expect(try inlined("w = let(k = 2) k * 3;\necho(w + 1);\n", at: "w =") == "echo((let(k = 2) k * 3) + 1);\n")
    }

    @Test func itWorksFromAUseAndWithNoUses() throws {
        #expect(try inlined("w = 3;\ncube(w);\n", at: "w)") == "cube(3);\n")
        #expect(try inlined("w = 3;\ncube(2);\n", at: "w =") == "cube(2);\n")
        #expect(try inlined("x = 1; w = 3; // the size\ncube(w);\n", at: "w =") == "x = 1;  // the size\ncube(3);\n")
    }

    @Test func aValueWhoseNamesWouldMeanSomethingElseIsRefused() throws {
        let text = try String(contentsOf: Fixture.folder.appending(path: "Refactoring/InlineShadowed.scad"), encoding: .utf8)
        #expect(throws: InlineRefusal.changesMeaning(name: "width", line: 10)) { try inline(text, at: "size =").get() }
    }

    @Test func whatHasNoOneValueIsRefused() throws {
        #expect(throws: InlineRefusal.notAnAssignment("r")) { try inline("module m(r) { cube(r); }\nm(1);\n", at: "r)", after: "cube(").get() }
        #expect(throws: InlineRefusal.notAnAssignment("i")) { try inline("for (i = [0 : 1]) cube(i);\n", at: "i)").get() }
        #expect(throws: InlineRefusal.dollarVariable("$fn")) { try inline("$fn = 8;\nsphere(1);\n", at: "$fn").get() }
        #expect(throws: InlineRefusal.reassigned(name: "w", lines: [1, 2])) { try inline("w = 1;\nw = 2;\ncube(w);\n", at: "w)").get() }
        #expect(InlineRefusal.reassigned(name: "w", lines: [1, 2, 4]).message == "`w` is assigned more than once, on lines 1, 2 and 4")
        #expect(throws: InlineRefusal.hasSideEffects("w")) { try inline("w = echo(\"hi\") 1;\ncube(w);\n", at: "w =").get() }
        #expect(throws: InlineRefusal.notAVariable) { try inline("cube(1);\n", at: "cube").get() }
    }

    @Test func whatTheFileEchoesIsTheSameAfter() async throws {
        let text = "a = 3;\nw = a * 2 + 1;\nmodule m(k) { echo(k * w, -w, w ^ 2); }\nm(4);\necho(w - 1, [w, w]);\n"
        let result = try inlined(text, at: "w =")
        let before = await Evaluation.run(Parser.parse(SourceText(text)))
        let after = await Evaluation.run(Parser.parse(SourceText(result)))
        #expect(!before.echoes.isEmpty)
        #expect(after.echoes.map(\.text) == before.echoes.map(\.text))
    }

    /// The proof has teeth: the same plan without the parentheses its uses
    /// need parses differently, and is refused.
    @Test func aPastedValueThatDoesntParseWholeIsRefused() throws {
        let text = "w = 1 + 2;\necho(w * 3);\n"
        let source = SourceText(text)
        let resolution = ScopeResolution(Parser.parse(source))
        let plan = try inline(text, at: "w =").get()
        let tree = Parser.parse(source)
        var statement: SyntaxNode?
        tree.root.walk { if $0.kind == .assignment { statement = $0 } }
        let assignment = try #require(statement)
        let value = try #require(assignment.nodes.last)
        let uses = resolution.uses.filter { $0.name == "w" }
        let bare = InlinePlan(name: plan.name, removal: plan.removal,
                              replacements: plan.replacements.map { InlinePlan.Edit(range: $0.range, text: plan.value) },
                              value: plan.value)
        #expect(plan.firstChangedMeaning(in: resolution, source: source, value: value, uses: uses, statement: assignment.range) == nil)
        #expect(bare.firstChangedMeaning(in: resolution, source: source, value: value, uses: uses, statement: assignment.range)
            == .changesMeaning(name: "w", line: 2))
    }
}
