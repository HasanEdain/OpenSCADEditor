import Foundation
import Testing
@testable import SCADEditor

/// Under `lazy-union`, `for`, `if`, `let`, `echo`, `assert`, `#` and
/// `children()` pass their children up to the call holding them, and the
/// top level keeps its children apart, so wrapping is refused where that
/// would change the model, as OpenSCAD 2026.10.31's `.csg` shows
/// (`LazyUnionCSGTests`). Each case is also run stock, where it groups.
@Suite("Child grouping — under lazy-union")
struct ChildGroupingLazyUnionTests {

    /// What Surround With wraps in `marked` (`|` a caret, `⟨…⟩` a
    /// selection), or why not, with and without `lazy-union`.
    private func wrapping(_ marked: String, lazyUnion: Bool = true) -> Result<String, SurroundRefusal> {
        var text = "", start = 0, end = 0
        for character in marked {
            switch character {
            case "|": start = text.utf8.count; end = start
            case "⟨": start = text.utf8.count
            case "⟩": end = text.utf8.count
            default: text.append(character)
            }
        }
        let range = SourceRange(start: SourceOffset(utf8: start), end: SourceOffset(utf8: end))
            ?? SourceRange(emptyAt: SourceOffset(utf8: 0))
        let features: Set<String> = lazyUnion ? [ChildGrouping.lazyUnionFeature] : []
        let resolution = ScopeResolution(Parser.parse(SourceText(text)), features: features)
        return SurroundTarget.find(range, in: resolution).map { SourceText(text).string(in: $0.range) }
    }

    /// Refused under `lazy-union` with `refusal`, wrapped stock.
    private func expectRefusedOnlyUnderLazyUnion(_ marked: String, _ refusal: ChildGrouping.Refusal,
                                                 sourceLocation: SourceLocation = #_sourceLocation) {
        #expect(wrapping(marked) == .failure(.grouping(refusal)), sourceLocation: sourceLocation)
        #expect((try? wrapping(marked, lazyUnion: false).get()) != nil, sourceLocation: sourceLocation)
    }

    @Test(arguments: [
        "for (i = [1:2]) { ⟨cube(i); sphere(i);⟩ }",
        "if (a) { ⟨cube(1); sphere(1);⟩ }",
        "if (a) cube(9); else { ⟨cube(1); sphere(1);⟩ }",
        "let (a = 1) { ⟨cube(a); sphere(a);⟩ }",
        "echo(1) { ⟨cube(1); sphere(1);⟩ }",
        "assert(true) { ⟨cube(1); sphere(1);⟩ }",
        "#for (i = [1:2]) { ⟨cube(i); sphere(i);⟩ }",
        "for (i = [1:2]) let (a = i) if (a) { ⟨cube(a); sphere(a);⟩ }",
    ])
    func whatPassesItsChildrenUpLeavesThemToTheCallAbove(_ inner: String) {
        expectRefusedOnlyUnderLazyUnion("intersection() { \(inner) }", .separates("intersection"))
        expectRefusedOnlyUnderLazyUnion("difference() { \(inner) }", .firstOfDifference)
    }

    @Test func aDifferencesLaterChildrenStillGroup() {
        #expect(wrapping("difference() { cube(9); for (i = [1:2]) { ⟨cube(i); sphere(i);⟩ } }") == .success("cube(i); sphere(i);"))
        // Before the run in the body, in every pass.
        #expect(wrapping("difference() { for (i = [1:2]) { cube(9); ⟨cube(i); sphere(i);⟩ } }") == .success("cube(i); sphere(i);"))
    }

    @Test func oneCertainChildMayBeWrappedAnywhere() {
        #expect(wrapping("intersection() { for (i = [1:2]) { |cube(i); } }") == .success("cube(i);"))
        #expect(wrapping("|cube(1);\nsphere(1);") == .success("cube(1);"))
    }

    /// A `for` or `let` may make no child or many.
    @Test func aForOrLetIsNoLongerOneCertainChild() {
        expectRefusedOnlyUnderLazyUnion("difference() { |for (i = [1:2]) cube(i); sphere(1); }", .firstOfDifference)
        expectRefusedOnlyUnderLazyUnion("intersection() { cube(1); |let (a = 1) cube(a); }", .separates("intersection"))
        // Nor is one certain before the run.
        expectRefusedOnlyUnderLazyUnion("difference() { for (i = [1:2]) cube(i); ⟨cube(1); sphere(1);⟩ }", .firstOfDifference)
    }

    @Test func theTopLevelKeepsItsChildrenApart() {
        expectRefusedOnlyUnderLazyUnion("⟨cube(1); sphere(1);⟩", .topLevel)
        expectRefusedOnlyUnderLazyUnion("for (i = [1:2]) { ⟨cube(i); sphere(i);⟩ }", .topLevel)
        expectRefusedOnlyUnderLazyUnion("|for (i = [1:2]) cube(i);", .topLevel)
        expectRefusedOnlyUnderLazyUnion("difference() { cube(9); !for (i = [1:2]) { ⟨cube(i); sphere(i);⟩ } }", .topLevel)
    }

    /// What isn't in the model, and a module's own body, group freely.
    @Test func backgroundDisabledAndModuleBodiesGroup() {
        #expect(wrapping("intersection() { %for (i = [1:2]) { ⟨cube(i); sphere(i);⟩ } }") == .success("cube(i); sphere(i);"))
        #expect(wrapping("intersection() { *for (i = [1:2]) { ⟨cube(i); sphere(i);⟩ } }") == .success("cube(i); sphere(i);"))
        #expect(wrapping("module m() { ⟨cube(1); sphere(1);⟩ }") == .success("cube(1); sphere(1);"))
        #expect(wrapping("union() { for (i = [1:2]) { ⟨cube(i); sphere(i);⟩ } }") == .success("cube(i); sphere(i);"))
    }

    @Test func aModulePassingItsChildrenWhereTheyAreTreatedApartSeparates() {
        expectRefusedOnlyUnderLazyUnion("module m() { difference() children(); }\nm() { ⟨cube(1); cube(2);⟩ }", .separates("m"))
        expectRefusedOnlyUnderLazyUnion("module m() { intersection() for (i = [0:1]) children(); }\nm() { ⟨cube(1); cube(2);⟩ }", .separates("m"))
        #expect(wrapping("module m() { children(); }\nm() { ⟨cube(1); cube(2);⟩ }") == .success("cube(1); cube(2);"))
        #expect(wrapping("module m() { difference() { cube(9); children(); } }\nm() { ⟨cube(1); cube(2);⟩ }") == .success("cube(1); cube(2);"))
    }

    /// `children()` passes up as many children as the module was given.
    @Test func childrenIsNoLongerOneCertainChild() {
        expectRefusedOnlyUnderLazyUnion("module m() { difference() { |children(); cube(1); } }", .firstOfDifference)
    }

    /// Reading a recursive module stops, and takes it to treat its children apart.
    @Test func aRecursiveModuleIsReadToALimit() {
        #expect(wrapping("module m() { m() children(); }\nm() { ⟨cube(1); cube(2);⟩ }") == .failure(.grouping(.separates("m"))))
    }
}
