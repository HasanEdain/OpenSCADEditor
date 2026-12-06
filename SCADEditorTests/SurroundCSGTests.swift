import Foundation
import Testing
@testable import SCADEditor

/// Surround With… `union()` on the refactorings' knob
/// (`Fixtures/Refactoring/RenameCase.scad`) leaves the model OpenSCAD makes
/// unchanged wherever `ChildGrouping` allows it, as its flattened CSG shows
/// (`CSGShape`), and the grouping it refuses would change it.
@Suite("Surround With — the same model in OpenSCAD's CSG", .serialized, .timeLimit(.minutes(2)),
       .enabled(if: GoldenAnswers.openSCADIsPinned, "OpenSCAD \(OpenSCADVersion.required) isn't installed in /Applications"))
struct SurroundCSGTests {

    private static let path = "Refactoring/RenameCase.scad"
    private static let union = CompletionItem(name: "union", namespace: .module, isBuiltin: true, origin: nil, definition: nil)
    /// The grips and both holes: the difference's children after its first.
    private static let cuts = "around(grip_count, radius) cylinder(h = 3 * height, r = grip_radius, center = true);\n    cylinder(h = 3 * height, r = hole_radius, center = true,$fn=6);\n\tcylinder(h = inset_height, r = hole_radius*2, center = true,$fn=6);"

    private func knob() throws -> String {
        try String(contentsOf: Fixture.folder.appending(path: Self.path), encoding: .utf8)
    }

    /// The knob with `selected` (its first occurrence) wrapped in `union()`, or why not.
    private func surrounding(_ selected: String) throws -> Result<String, SurroundRefusal> {
        let text = try knob()
        let source = SourceText(text)
        let resolution = ScopeResolution(Parser.parse(source))
        let found = try #require(text.range(of: selected), "\(selected) isn't in \(Self.path)")
        let start = text.utf8.distance(from: text.startIndex, to: found.lowerBound)
        let range = try #require(SourceRange(start: SourceOffset(utf8: start), end: SourceOffset(utf8: start + selected.utf8.count)))
        switch SurroundTarget.find(range, in: resolution) {
        case .failure(let refusal):
            return .failure(refusal)
        case .success(let target):
            let plan = try #require(SurroundPlan.make(wrapping: target, in: Self.union, resolution: resolution, indent: "    "))
            return .success((text as NSString).replacingCharacters(in: plan.range, with: plan.text))
        }
    }

    private func expectSameModel(surrounding selected: String) async throws {
        let text = try knob(), wrapped = try surrounding(selected).get()
        #expect(wrapped != text)
        let before = try await CSGShape.exported(from: text), after = try await CSGShape.exported(from: wrapped)
        #expect(after == before, "the model changed:\n\(wrapped)\n--- before\n\(before)\n--- after\n\(after)")
    }

    @Test func aDifferencesLaterChildrenWrappedTogetherMakeTheSameModel() async throws {
        try await expectSameModel(surrounding: Self.cuts)
    }

    @Test func aDifferencesFirstChildWrappedAloneMakesTheSameModel() async throws {
        let text = try knob()
        let first = try #require(text.range(of: "union() {")), end = try #require(text.range(of: "    }\n    around"))
        try await expectSameModel(surrounding: String(text[first.lowerBound ..< text.index(end.lowerBound, offsetBy: 5)]))
    }

    @Test func statementsUnionedTogetherMakeTheSameModel() async throws {
        try await expectSameModel(surrounding: "cylinder(h = height, r = radius);\n        translate([0, 0, height]) dome(radius, dome_height);")
    }

    /// The first child with the grips is refused; wrapped, OpenSCAD shows the model would change.
    @Test func aDifferencesFirstChildWithAnotherIsRefusedSinceTheModelWouldChange() async throws {
        let text = try knob()
        let first = try #require(text.range(of: "union() {")), grips = try #require(text.range(of: "center = true);"))
        let run = String(text[first.lowerBound ..< grips.upperBound])
        #expect(try surrounding(run) == .failure(.grouping(.firstOfDifference)))
        let wrapped = text.replacingOccurrences(of: run, with: "union() {\n" + run + "\n}")
        let before = try await CSGShape.exported(from: text), after = try await CSGShape.exported(from: wrapped)
        #expect(after != before)
    }
}
