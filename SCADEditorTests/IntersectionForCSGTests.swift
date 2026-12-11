import Foundation
import Testing
@testable import SCADEditor

/// `intersection_for` intersects every statement of every pass, so the
/// grouping rule refuses grouping several of its body's statements and
/// allows one alone, stock and under `lazy-union`, as the pinned OpenSCAD's
/// CSG shows (`WrapVerdict`).
@Suite("Child grouping — intersection_for against OpenSCAD's CSG", .serialized, .timeLimit(.minutes(2)),
       .enabled(if: GoldenAnswers.openSCADIsPinned, "OpenSCAD \(OpenSCADVersion.required) isn't installed in /Applications"))
struct IntersectionForCSGTests {

    private static let featureSets: [[String]] = [[], [ChildGrouping.lazyUnionFeature]]

    @Test(arguments: featureSets)
    func severalStatementsOfItsBodyWouldChangeTheModel(_ features: [String]) async throws {
        let marked = "intersection_for (i = [1:2]) { ⟨cube(i * 2); sphere(i);⟩ }"
        #expect(try await WrapVerdict.of(marked, features: features) == WrapVerdict(allowed: false, sameModel: false))
    }

    @Test(arguments: featureSets)
    func oneStatementAloneKeepsTheModel(_ features: [String]) async throws {
        let marked = "intersection_for (i = [1:2]) { ⟨cube(i * 2);⟩ sphere(i); }"
        #expect(try await WrapVerdict.of(marked, features: features) == WrapVerdict(allowed: true, sameModel: true))
    }
}
