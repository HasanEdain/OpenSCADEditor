import Foundation
import Testing
@testable import SCADEditor

/// Under `lazy-union`, the grouping rule (`ChildGrouping`) allows exactly
/// the wraps that keep the model: the pinned OpenSCAD, run with the
/// feature, exports the same flattened CSG (`CSGShape`) for each wrap it
/// allows, and a different one for each it refuses (`WrapVerdict`).
@Suite("Child grouping — lazy-union against OpenSCAD's CSG", .serialized, .timeLimit(.minutes(2)),
       .enabled(if: GoldenAnswers.openSCADIsPinned, "OpenSCAD \(OpenSCADVersion.required) isn't installed in /Applications"))
struct LazyUnionCSGTests {

    private static let features = [ChildGrouping.lazyUnionFeature]

    @Test(arguments: [
        "difference() { cube(9); for (i = [1:2]) { ⟨cube(i); translate([5, 0, 0]) sphere(i);⟩ } }",
        "difference() { for (i = [1:2]) { cube(9); ⟨cube(i); sphere(i);⟩ } }",
        "module m() { difference() { cube(9); children(); } }\nm() { ⟨cube(3); sphere(1);⟩ }",
        "union() { for (i = [1:2]) { ⟨cube(i); sphere(i);⟩ } }",
        "intersection() { for (i = [1:2]) { ⟨cube(i);⟩ } }",
        "module m() { ⟨cube(1); sphere(1);⟩ }\nm();",
    ])
    func whatTheRuleAllowsKeepsTheModel(_ marked: String) async throws {
        #expect(try await WrapVerdict.of(marked, features: Self.features) == WrapVerdict(allowed: true, sameModel: true))
    }

    @Test(arguments: [
        "difference() { for (i = [1:2]) { ⟨cube(i); sphere(i);⟩ } }",
        "intersection() { if (true) { ⟨cube(3); sphere(2);⟩ } }",
        "difference() { ⟨for (i = [1:2]) cube(i);⟩ sphere(1); }",
        "⟨cube(2); translate([1, 1, 1]) cube(2);⟩",
        "for (i = [1:2]) { ⟨cube(i); translate([1, 1, 1]) sphere(i);⟩ }",
        "module m() { difference() children(); }\nm() { ⟨cube(3); sphere(1);⟩ }",
    ])
    func whatTheRuleRefusesWouldChangeTheModel(_ marked: String) async throws {
        #expect(try await WrapVerdict.of(marked, features: Self.features) == WrapVerdict(allowed: false, sameModel: false))
    }
}
