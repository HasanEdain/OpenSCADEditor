import Foundation
import Testing
@testable import SCADEditor

/// Inlining leaves the model OpenSCAD makes unchanged: its flattened CSG
/// (`CSGShape`) is the same before and after inlining the target fixture's
/// variable and the knob's (`Fixtures/Refactoring/RenameCase.scad`).
/// OpenSCAD is the oracle for what the inline's own proof can't see.
@Suite("Inline — the same model in OpenSCAD's CSG", .serialized, .timeLimit(.minutes(2)),
       .enabled(if: GoldenAnswers.openSCADIsPinned, "OpenSCAD \(OpenSCADVersion.required) isn't installed in /Applications"))
struct InlineCSGTests {

    private func fixture(_ path: String) throws -> String {
        try String(contentsOf: Fixture.folder.appending(path: "Refactoring/\(path)"), encoding: .utf8)
    }

    /// `text` with the variable whose assignment starts `assignment` inlined.
    private func inlining(_ assignment: String, in text: String) throws -> String {
        let source = SourceText(text)
        let found = try #require(text.range(of: assignment), "\(assignment) isn't there")
        let offset = SourceOffset(utf8: text.utf8.distance(from: text.startIndex, to: found.lowerBound))
        let plan = try InlinePlan.make(at: offset, in: ScopeResolution(Parser.parse(source)), source: source).get()
        return plan.applied(to: source)
    }

    private func expectSameModel(inlining assignment: String, in text: String) async throws {
        let inlined = try inlining(assignment, in: text)
        #expect(inlined != text)
        let before = try await CSGShape.exported(from: text), after = try await CSGShape.exported(from: inlined)
        #expect(after == before, "the model changed:\n\(inlined)\n--- before\n\(before)\n--- after\n\(after)")
    }

    @Test func theTargetsVariable() async throws {
        try await expectSameModel(inlining: "radius = 4", in: try fixture("InlineTarget.scad"))
    }

    @Test(arguments: ["height = 15", "hole_radius = 2", "dome_height = 3", "inset_height = 3", "angle = step"])
    func theKnobsVariables(_ assignment: String) async throws {
        try await expectSameModel(inlining: assignment, in: try fixture("RenameCase.scad"))
    }

    /// The check has teeth: the paste without the parentheses its use needs
    /// is another model, and the inline's own paste isn't.
    @Test func aPasteWithoutItsParenthesesIsAnotherModel() async throws {
        let text = "w = 1 + 2;\ncube(w * 3);\n"
        let before = try await CSGShape.exported(from: text)
        #expect(try await CSGShape.exported(from: "cube(1 + 2 * 3);\n") != before)
        #expect(try await CSGShape.exported(from: try inlining("w = ", in: text)) == before)
    }
}
