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
    private static let openSCAD = GoldenAnswers.openSCADApp.appending(path: "Contents/MacOS/OpenSCAD")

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

    /// OpenSCAD's CSG of `text`, normalized.
    private func shape(of text: String) async throws -> CSGShape {
        let folder = FileManager.default.temporaryDirectory.appending(path: "ExtractCSG-\(UUID().uuidString)")
        try FileManager.default.createDirectory(at: folder, withIntermediateDirectories: true)
        defer { try? FileManager.default.removeItem(at: folder) }
        let file = folder.appending(path: "model.scad"), csg = folder.appending(path: "model.csg")
        try text.write(to: file, atomically: true, encoding: .utf8)
        let result = try await ProcessRunner.run(executable: Self.openSCAD, arguments: [
            "-o", csg.path(percentEncoded: false), file.path(percentEncoded: false),
        ])
        let written = try String(contentsOf: csg, encoding: .utf8)
        #expect(!written.isEmpty, "OpenSCAD wrote no CSG:\n\(result.output)")
        return CSGShape.parse(written).normalized
    }

    private func expectSameModel(extracting selected: String, named name: String) async throws {
        let text = try knob()
        let plan = try extracting(selected, named: name).get()
        let extracted = plan.applied(to: SourceText(text))
        let before = try await shape(of: text), after = try await shape(of: extracted)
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

    /// Two of `difference`'s children made one call's would subtract their
    /// union rather than each: refused, and OpenSCAD shows why.
    @Test func severalChildrenOfADifferenceAreRefusedSinceTheModelWouldChange() async throws {
        let holes = "cylinder(h = 3 * height, r = hole_radius, center = true,$fn=6);\n\tcylinder(h = inset_height, r = hole_radius*2, center = true,$fn=6);"
        #expect(throws: ExtractRefusal.separatesChildren("difference")) { try extracting(holes, named: "holes").get() }
        // What extracting them would write: a module holding both, called in their place.
        let text = try knob()
        let call = text.replacingOccurrences(of: holes, with: "holes();")
        #expect(call != text)
        let extracted = "module holes() {\n" + holes + "\n}\n\n" + call
        let before = try await shape(of: text), after = try await shape(of: extracted)
        #expect(after != before)
    }
}
