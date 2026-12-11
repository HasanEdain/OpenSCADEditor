import Foundation
import Testing
@testable import SCADEditor

/// Under `lazy-union`, the grouping rule (`ChildGrouping`) allows exactly
/// the wraps that keep the model: the pinned OpenSCAD, run with the
/// feature, exports the same flattened CSG (`CSGShape`) for each wrap it
/// allows, and a different one for each it refuses.
@Suite("Child grouping — lazy-union against OpenSCAD's CSG", .serialized, .timeLimit(.minutes(2)),
       .enabled(if: GoldenAnswers.openSCADIsPinned, "OpenSCAD \(OpenSCADVersion.required) isn't installed in /Applications"))
struct LazyUnionCSGTests {

    private static let features = [ChildGrouping.lazyUnionFeature]

    /// `marked`'s text, its `⟨…⟩` selection, and the selection's statements.
    private func selection(_ marked: String) throws -> (text: String, selected: String, run: [SyntaxNode], tree: SyntaxTree, resolution: ScopeResolution) {
        let open = try #require(marked.range(of: "⟨")), close = try #require(marked.range(of: "⟩"))
        let selected = String(marked[open.upperBound ..< close.lowerBound])
        let text = marked.replacingOccurrences(of: "⟨", with: "").replacingOccurrences(of: "⟩", with: "")
        let start = marked.utf8.distance(from: marked.startIndex, to: open.lowerBound)
        let range = try #require(SourceRange(start: SourceOffset(utf8: start), end: SourceOffset(utf8: start + selected.utf8.count)))
        let tree = Parser.parse(SourceText(text))
        let found = try #require(ExtractSelection.find(range, in: tree), "no statements selected in \(marked)")
        return (text, selected, found.nodes, tree, ScopeResolution(tree, features: Set(Self.features)))
    }

    /// Whether the rule allows wrapping the selection, and whether
    /// OpenSCAD's model under `lazy-union` stays the same when it is wrapped.
    private func verdicts(_ marked: String) async throws -> (allowed: Bool, sameModel: Bool) {
        let (text, selected, run, tree, resolution) = try selection(marked)
        let allowed = ChildGrouping.refusal(wrapping: run, in: tree, resolution: resolution) == nil
        let wrapped = text.replacingOccurrences(of: selected, with: "union() { \(selected) }")
        let before = try await CSGShape.exported(from: text, features: Self.features)
        let after = try await CSGShape.exported(from: wrapped, features: Self.features)
        return (allowed, before == after)
    }

    @Test(arguments: [
        "difference() { cube(9); for (i = [1:2]) { ⟨cube(i); translate([5, 0, 0]) sphere(i);⟩ } }",
        "difference() { for (i = [1:2]) { cube(9); ⟨cube(i); sphere(i);⟩ } }",
        "module m() { difference() { cube(9); children(); } }\nm() { ⟨cube(3); sphere(1);⟩ }",
        "union() { for (i = [1:2]) { ⟨cube(i); sphere(i);⟩ } }",
        "intersection() { for (i = [1:2]) { ⟨cube(i);⟩ } }",
        "module m() { ⟨cube(1); sphere(1);⟩ }\nm();",
    ])
    func whatTheRuleAllowsKeepsTheModel(_ marked: String) async throws {
        let (allowed, sameModel) = try await verdicts(marked)
        #expect(allowed)
        #expect(sameModel)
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
        let (allowed, sameModel) = try await verdicts(marked)
        #expect(!allowed)
        #expect(!sameModel)
    }
}
