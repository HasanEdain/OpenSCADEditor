import Foundation
import Testing
@testable import SCADEditor

/// Extracts on the refactorings' knob (`Fixtures/Refactoring/RenameCase.scad`)
/// leave the model OpenSCAD makes unchanged: its flattened CSG, with what a
/// module call adds and doesn't change taken out (`CSGShape`), is the same
/// before and after. OpenSCAD is the oracle for what the extract's own
/// proof, by names, can't see.
@Suite("Extract — the same model in OpenSCAD's CSG", .serialized, .timeLimit(.minutes(2)),
       .enabled(if: GoldenAnswers.openSCADIsPinned, "OpenSCAD \(OpenSCADVersion.required) isn't installed in /Applications"))
struct ExtractCSGTests {

    private static let path = "Refactoring/RenameCase.scad"

    private func knob() throws -> String {
        try String(contentsOf: Fixture.folder.appending(path: Self.path), encoding: .utf8)
    }

    /// The knob with `selected` (its first occurrence) extracted as `name`.
    private func extracting(_ selected: String, named name: String) throws -> Result<ExtractPlan, ExtractRefusal> {
        let text = try knob()
        let source = SourceText(text)
        let found = try #require(text.range(of: selected), "\(selected) isn't in \(Self.path)")
        let start = text.utf8.distance(from: text.startIndex, to: found.lowerBound)
        let range = try #require(SourceRange(start: SourceOffset(utf8: start), end: SourceOffset(utf8: start + selected.utf8.count)))
        return ExtractPlan.make(selecting: range, named: name, in: ScopeResolution(Parser.parse(source)), source: source)
    }

    private func expectSameModel(extracting selected: String, named name: String) async throws {
        let text = try knob()
        let plan = try extracting(selected, named: name).get()
        let extracted = plan.applied(to: SourceText(text))
        let before = try await CSGShape.exported(from: text), after = try await CSGShape.exported(from: extracted)
        #expect(after == before, "the model changed:\n\(extracted)\n--- before\n\(before)\n--- after\n\(after)")
    }

    @Test func statementsUnionedTogetherMakeTheSameModel() async throws {
        try await expectSameModel(extracting: """
            cylinder(h = height, r = radius);
                    translate([0, 0, height]) dome(radius, dome_height);
            """, named: "body")
    }

    @Test func aStatementTakingParametersMakesTheSameModel() async throws {
        try await expectSameModel(extracting: "scale([1, 1, rise / base]) sphere(r = base);", named: "squashed")
    }

    @Test func anExpressionMakesTheSameModel() async throws {
        try await expectSameModel(extracting: "step * 360 / count", named: "turn")
    }

    /// A − B − C is A − (B ∪ C): the holes, after the difference's first child, extract together.
    @Test func aDifferencesLaterChildrenMakeTheSameModel() async throws {
        try await expectSameModel(extracting: "cylinder(h = 3 * height, r = hole_radius, center = true,$fn=6);\n\tcylinder(h = inset_height, r = hole_radius*2, center = true,$fn=6);",
                                  named: "holes")
    }

    /// The difference's first child with the grips is refused; extracted, OpenSCAD shows the model would change.
    @Test func aDifferencesFirstChildWithAnotherIsRefusedSinceTheModelWouldChange() async throws {
        let text = try knob()
        let first = try #require(text.range(of: "union() {")), grips = try #require(text.range(of: "center = true);"))
        let moved = String(text[first.lowerBound ..< grips.upperBound])
        #expect(throws: ExtractRefusal.grouping(.firstOfDifference)) { try extracting(moved, named: "body").get() }
        // What extracting them would write: a module holding both, called in their place.
        let extracted = "module body() {\n" + moved + "\n}\n\n" + text.replacingOccurrences(of: moved, with: "body();")
        let before = try await CSGShape.exported(from: text), after = try await CSGShape.exported(from: extracted)
        #expect(after != before)
    }
}
