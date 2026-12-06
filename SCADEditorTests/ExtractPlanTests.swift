import Foundation
import Testing
@testable import SCADEditor

/// Extracting a selection into a new top-level module or function: what it
/// writes, its parameters and defaults, and when it refuses.
@Suite("Extract — a selection into a module or function")
struct ExtractPlanTests {

    /// The plan extracting `selected` (its first occurrence, or the one after `after`) from `text`.
    private func extract(_ text: String, _ selected: String, after: String = "",
                         named name: String = "part") throws -> Result<ExtractPlan, ExtractRefusal> {
        let source = SourceText(text)
        let resolution = ScopeResolution(Parser.parse(source))
        let from = after.isEmpty ? text.startIndex : try #require(text.range(of: after)).upperBound
        let found = try #require(text.range(of: selected, range: from ..< text.endIndex))
        let start = text.utf8.distance(from: text.startIndex, to: found.lowerBound)
        let range = try #require(SourceRange(start: SourceOffset(utf8: start),
                                             end: SourceOffset(utf8: start + selected.utf8.count)))
        return ExtractPlan.make(selecting: range, named: name, in: resolution, source: source)
    }

    private func applied(_ text: String, _ selected: String, after: String = "", named name: String = "part") throws -> String {
        try extract(text, selected, after: after, named: name).get().applied(to: SourceText(text))
    }

    @Test func statementsBecomeAModuleTakingWhatTheTopLevelCantSee() throws {
        let text = "module knob(r) {\n    depth = 5;\n    translate([0, 0, depth]) cylinder(r = r, h = 2);\n}\nknob(3);\n"
        let result = try applied(text, "translate([0, 0, depth]) cylinder(r = r, h = 2);")
        #expect(result == """
            module part(depth = 5, r) {
                translate([0, 0, depth]) cylinder(r = r, h = 2);
            }

            module knob(r) {
                depth = 5;
                part(depth = depth, r = r);
            }
            knob(3);

            """)
    }

    @Test func aTopLevelVariableIsReadDirectly() throws {
        #expect(try applied("w = 2;\ncube(w);\n", "cube(w);") == "w = 2;\nmodule part() {\n    cube(w);\n}\n\npart();\n")
    }

    @Test func anExpressionBecomesAFunction() throws {
        let result = try applied("module m(a) {\n  cube(a * 2 + 1);\n}\nm(1);\n", "a * 2 + 1", named: "value")
        #expect(result == "function value(a) = a * 2 + 1;\n\nmodule m(a) {\n  cube(value(a = a));\n}\nm(1);\n")
    }

    @Test func aLetVariableIsAParameterWithoutADefault() throws {
        let result = try applied("y = let(a = 2) a + 1;\necho(y);\n", "a + 1", named: "value")
        #expect(result == "function value(a) = a + 1;\n\ny = let(a = 2) value(a = a);\necho(y);\n")
    }

    @Test func aConstantDefaultIsItsWorkedOutValue() throws {
        let text = "module m() {\n  w = 2 * 3;\n  t = \"a\";\n  v = [1, true];\n  n = w + 1;\n  echo(w, t, v, n);\n}\nm();\n"
        let plan = try extract(text, "echo(w, t, v, n);").get()
        #expect(plan.parameters.map(\.name) == ["w", "t", "v", "n"])
        #expect(plan.parameters.map(\.defaultText) == ["6", "\"a\"", "[1, true]", nil])           // n reads w
    }

    @Test func linesKeepTheirIndentationAndComments() throws {
        let text = "module m(s) {\n    // the post\n    translate([0, 0, s])\n        cube(s); // top\n}\nm(1);\n"
        let result = try applied(text, "translate([0, 0, s])\n        cube(s);")
        #expect(result.hasPrefix("module part(s) {\n    translate([0, 0, s])\n        cube(s);\n}\n\n"))
        #expect(result.contains("    // the post\n    part(s = s); // top\n"))
    }

    @Test func spacesAndCommentsAtTheEdgesDontCount() throws {
        let plan = try extract("cube(1);  // a\nsphere(2);\n", "cube(1);  // a\n").get()
        #expect(plan.call.text == "part();")
    }

    @Test func aSelectionThatIsntWholeIsRefused() throws {
        #expect(throws: ExtractRefusal.notWhole) { try extract("cube(1);\n", "cube(").get() }
        #expect(throws: ExtractRefusal.notWhole) { try extract("x = 1 + 2 * 3;\necho(x);\n", "1 + 2").get() }
        #expect(throws: ExtractRefusal.notWhole) { try extract("cube(1);\n", "ub").get() }
        #expect(throws: ExtractRefusal.notWhole) { try extract("cube(1);\n", "\n").get() }
    }

    @Test func whatCantMoveIsRefusedWithItsReason() throws {
        #expect(throws: ExtractRefusal.containsDefinition) {
            try extract("module a() { cube(1); }\na();\n", "module a() { cube(1); }").get()
        }
        #expect(throws: ExtractRefusal.usesChildren) {
            try extract("module m() {\n  translate([1, 0, 0]) children();\n}\nm() cube(1);\n", "translate([1, 0, 0]) children();").get()
        }
        #expect(throws: ExtractRefusal.assignsUsedLater(name: "h", line: 3)) {
            try extract("module m() {\n  h = 2;\n  cube(h);\n}\nm();\n", "h = 2;").get()
        }
        #expect(throws: ExtractRefusal.usesLocalDefinition("peg")) {
            try extract("module m() {\n  module peg() { cube(1); }\n  peg();\n}\nm();\n", "peg();", after: "}").get()
        }
    }

    @Test func severalChildrenOfACallTreatingThemApartAreRefused() throws {
        let pair = "cube(1);\n  sphere(1);"
        #expect(throws: ExtractRefusal.grouping(.firstOfDifference)) {
            try extract("difference() {\n  \(pair)\n  cylinder(1);\n}\n", pair).get()
        }
        #expect(throws: ExtractRefusal.grouping(.separates("intersection"))) {
            try extract("intersection() {\n  \(pair)\n}\n", pair).get()
        }
        // A module reading its children by index, and one the file doesn't define.
        #expect(throws: ExtractRefusal.grouping(.separates("first"))) {
            try extract("module first() { children(0); }\nfirst() {\n  \(pair)\n}\n", pair).get()
        }
        #expect(throws: ExtractRefusal.grouping(.separates("lib_part"))) {
            try extract("lib_part() {\n  \(pair)\n}\n", pair).get()
        }
    }

    /// A bare block's statements are its parent's children, so they count as the call's.
    @Test func childrenInABareBlockAreTheCallsToo() throws {
        let pair = "cube(1); sphere(1);"
        #expect(throws: ExtractRefusal.grouping(.firstOfDifference)) {
            try extract("difference() {\n  { \(pair) }\n  cylinder(1);\n}\n", pair).get()
        }
        #expect(throws: Never.self) { try extract("difference() {\n  cylinder(1);\n  { \(pair) }\n}\n", pair).get() }
    }

    /// Extracted, a statement that may make nothing becomes a call, always a child: it can't be a difference's first.
    @Test func aMaybeChildFirstInADifferenceIsRefused() throws {
        #expect(throws: ExtractRefusal.grouping(.firstOfDifference)) {
            try extract("difference() {\n  if (true) cube(1);\n  sphere(1);\n}\n", "if (true) cube(1);").get()
        }
    }

    @Test func childrenThatAreUnionedOrAloneCanBeExtracted() throws {
        let pair = "cube(1);\n  sphere(1);"
        #expect(throws: Never.self) { try extract("union() {\n  \(pair)\n}\n", pair).get() }
        #expect(throws: Never.self) { try extract("translate([1, 0, 0]) {\n  \(pair)\n}\n", pair).get() }
        #expect(throws: Never.self) { try extract("module all() { children(); }\nall() {\n  \(pair)\n}\n", pair).get() }
        #expect(throws: Never.self) { try extract("difference() {\n  cube(1);\n  sphere(1);\n}\n", "sphere(1);").get() }
    }

    /// A − B − C is A − (B ∪ C): a difference's children after its first extract together.
    @Test func aDifferencesLaterChildrenExtractTogether() throws {
        let pair = "cube(1);\n  sphere(1);"
        let plan = try extract("difference() {\n  cylinder(1);\n  \(pair)\n}\n", pair).get()
        #expect(plan.call.text == "part();")
    }

    @Test func theNameMustBeFreeAndAName() throws {
        let text = "module knob() { cube(1); }\nknob();\nsphere(1);\n"
        #expect(throws: ExtractRefusal.notAName("1x")) { try extract(text, "sphere(1);", named: "1x").get() }
        #expect(throws: ExtractRefusal.hidesBuiltin("cube")) { try extract(text, "sphere(1);", named: "cube").get() }
        #expect(throws: ExtractRefusal.alreadyDefined(name: "knob", line: 1)) { try extract(text, "sphere(1);", named: "knob").get() }
    }

    @Test func whatTheFileEchoesIsTheSameAfter() async throws {
        let text = "size = 4;\nmodule knob(r) {\n  depth = 5;\n  for (i = [0 : 1]) echo(i, r, depth, size);\n}\nknob(3);\n"
        let extracted = try applied(text, "for (i = [0 : 1]) echo(i, r, depth, size);")
        let before = await Evaluation.run(Parser.parse(SourceText(text)))
        let after = await Evaluation.run(Parser.parse(SourceText(extracted)))
        #expect(!before.echoes.isEmpty)
        #expect(after.echoes.map(\.text) == before.echoes.map(\.text))
        #expect(after.diagnostics.isEmpty)
    }

    /// The proof has teeth: the same plan with its definition's parameters
    /// left out, or its definition missing, is refused.
    @Test func aDefinitionThatLosesItsParametersIsRefused() throws {
        let text = "module m(a) {\n  cube(a);\n}\nm(1);\n"
        let plan = try extract(text, "cube(a);").get()
        let source = SourceText(text)
        let resolution = ScopeResolution(Parser.parse(source))
        let selection = plan.call.range
        let moved = resolution.uses.filter { selection.start <= $0.range.start && $0.range.end <= selection.end }
        func proof(_ definition: String) -> ExtractRefusal? {
            let broken = ExtractPlan(kind: plan.kind, name: plan.name, parameters: plan.parameters,
                                     definition: ExtractPlan.Edit(range: plan.definition.range, text: definition), call: plan.call)
            return broken.firstChangedMeaning(in: resolution, source: source, moved: moved, defined: [], selection: selection)
        }
        #expect(proof(plan.definition.text) == nil)
        #expect(proof("module part() {\n    cube(a);\n}\n\n") == .changesMeaning(name: "a", line: 2))
        #expect(proof("// nothing\n") == .changesMeaning(name: "part", line: 2))
    }

    @Test func valuesAreWrittenToReadBackExactly() {
        #expect(Value.number(6).literalText == "6")
        #expect(Value.number(-2).literalText == "-2")
        #expect(Value.number(1.0 / 3).literalText == "0.3333333333333333")
        #expect(Value.string("a\"b\\\n é").literalText == "\"a\\\"b\\\\\\n é\"")
        #expect(Value.vector([.number(1), .bool(true), .vector([])]).literalText == "[1, true, []]")
        #expect(Value.number(.nan).literalText == nil)
        #expect(Value.number(.infinity).literalText == nil)
        #expect(Value.undef.literalText == nil)
        #expect(Value.vector([.number(1), .undef]).literalText == nil)
    }
}
