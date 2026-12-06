import Foundation
import Testing
@testable import SCADEditor

/// What Surround With… writes, and the modules it offers.
@Suite("Surround With — the text written and the modules offered")
struct SurroundPlanTests {

    private func builtin(_ name: String) -> CompletionItem {
        CompletionItem(name: name, namespace: .module, isBuiltin: true, origin: nil, definition: nil)
    }

    /// The text after wrapping what `marked` marks in `item`, and its plan.
    private func surrounding(_ marked: String, in item: CompletionItem, indent: String = "    ") throws -> (String, SurroundPlan) {
        let (text, found) = SurroundTargetTests.find(marked)
        let resolution = ScopeResolution(Parser.parse(SourceText(text)))
        let target = try found.get()
        let plan = try #require(SurroundPlan.make(wrapping: target, in: item, resolution: resolution, indent: indent))
        return ((text as NSString).replacingCharacters(in: plan.range, with: plan.text), plan)
    }

    @Test func aStatementIsWrappedInTheCallWithItsArgumentsAsPlaceholders() throws {
        let (result, plan) = try surrounding("|cube(10); // lid\n", in: builtin("translate"))
        #expect(result == "translate([x, y, z]) {\n    cube(10); // lid\n}\n")
        let placeholders = plan.call.placeholders.map { (plan.call.text as NSString).substring(with: $0) }
        #expect(placeholders == ["x", "y", "z"])
        #expect(plan.caret == ("translate([x, y, z]) {" as NSString).length)
    }

    @Test func aRunIsWrappedAtItsFirstLinesIndentation() throws {
        let (result, _) = try surrounding("difference() {\n  cube(9);\n  ⟨cube(1);\n  sphere(1);⟩\n}", in: builtin("union"), indent: "  ")
        #expect(result == "difference() {\n  cube(9);\n  union() {\n    cube(1);\n    sphere(1);\n  }\n}")
    }

    @Test func aModuleOfYoursTakesItsParametersAsPlaceholders() throws {
        let text = "module around(count, distance) { children(); }\n"
        let resolution = ScopeResolution(Parser.parse(SourceText(text + "cube(1);")))
        let item = try #require(SurroundCandidates.items(matching: "ar", at: SourceText(text).end, in: resolution).first)
        let (result, _) = try surrounding(text + "|cube(1);", in: item)
        #expect(result == text + "around(count, distance) {\n    cube(1);\n}")
    }

    @Test func theListOffersModulesTakingChildrenAndYoursThatCallThem() {
        let text = """
            module around(n) { for (i = [0 : n - 1]) rotate([0, 0, i]) children(); }
            module plate() { cube(1); }
            module outer() { module inner() { children(); } inner() cube(1); }
            cube(1);
            """
        let source = SourceText(text)
        let resolution = ScopeResolution(Parser.parse(source))
        let names = SurroundCandidates.items(matching: "", at: source.end, in: resolution).map(\.name)
        #expect(names.first == "around")
        #expect(!names.contains("plate"))
        #expect(!names.contains("outer"))
        #expect(names.contains("translate") && names.contains("difference") && names.contains("linear_extrude"))
        for leftOut in ["echo", "assert", "intersection_for", "children", "cube", "sphere", "text"] {
            #expect(!names.contains(leftOut), "\(leftOut)")
        }
    }

    @Test func theListFiltersAsCompletionDoes() {
        let resolution = ScopeResolution(Parser.parse(SourceText("")))
        let names = SurroundCandidates.items(matching: "TR", at: SourceText("").end, in: resolution).map(\.name)
        #expect(names == ["translate"])
        #expect(SurroundCandidates.items(matching: "zz", at: SourceText("").end, in: resolution).isEmpty)
    }

    @Test func aModuleOfYoursHidesTheBuiltinOfItsName() {
        let text = "module color(c) { children(); }\n"
        let resolution = ScopeResolution(Parser.parse(SourceText(text)))
        let items = SurroundCandidates.items(matching: "col", at: SourceText(text).end, in: resolution)
        #expect(items.map(\.isBuiltin) == [false])
    }
}
