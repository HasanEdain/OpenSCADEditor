import Foundation
import Testing
@testable import SCADEditor

/// Whether the grouping rule (`ChildGrouping`) allows wrapping a selection
/// in `union()`, and whether the pinned OpenSCAD, with the same features,
/// exports the same flattened CSG (`CSGShape`) once it is wrapped. The rule
/// is right when the two agree.
struct WrapVerdict: Equatable {

    let allowed: Bool
    let sameModel: Bool

    /// The verdicts for `marked`, whose `⟨…⟩` marks the selection.
    static func of(_ marked: String, features: [String] = []) async throws -> WrapVerdict {
        let open = try #require(marked.range(of: "⟨")), close = try #require(marked.range(of: "⟩"))
        let selected = String(marked[open.upperBound ..< close.lowerBound])
        let text = marked.replacingOccurrences(of: "⟨", with: "").replacingOccurrences(of: "⟩", with: "")
        let start = marked.utf8.distance(from: marked.startIndex, to: open.lowerBound)
        let range = try #require(SourceRange(start: SourceOffset(utf8: start), end: SourceOffset(utf8: start + selected.utf8.count)))
        let tree = Parser.parse(SourceText(text))
        let found = try #require(ExtractSelection.find(range, in: tree), "no statements selected in \(marked)")
        let resolution = ScopeResolution(tree, features: Set(features))
        let allowed = ChildGrouping.refusal(wrapping: found.nodes, in: tree, resolution: resolution) == nil
        let wrapped = text.replacingOccurrences(of: selected, with: "union() { \(selected) }")
        let before = try await CSGShape.exported(from: text, features: features)
        let after = try await CSGShape.exported(from: wrapped, features: features)
        return WrapVerdict(allowed: allowed, sameModel: before == after)
    }
}
