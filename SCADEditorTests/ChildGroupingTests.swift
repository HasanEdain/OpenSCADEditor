import Foundation
import Testing
@testable import SCADEditor

/// Whether a run of a call's children may become one child: only where
/// that keeps the model, children read as OpenSCAD reads them, a bare
/// block's flattened into its parent's.
@Suite("Child grouping — wrapping children keeps the model")
struct ChildGroupingTests {

    private func wrapping(_ marked: String) -> Result<String, SurroundRefusal> {
        SurroundTargetTests.wrapped(marked)
    }

    @Test func underAUnionAnyRunGroups() {
        #expect(wrapping("union() { ⟨cube(1); sphere(1);⟩ }") == .success("cube(1); sphere(1);"))
        #expect(wrapping("translate([1, 0, 0]) { ⟨cube(1); sphere(1);⟩ }") == .success("cube(1); sphere(1);"))
    }

    @Test func aDifferencesLaterChildrenGroup() {
        #expect(wrapping("difference() { cube(9); ⟨cube(1); sphere(1);⟩ }") == .success("cube(1); sphere(1);"))
        // After a certain first child, a maybe-child or an assignment before the run changes nothing.
        #expect(wrapping("difference() { cube(9); if (a) cube(2); ⟨cube(1); sphere(1);⟩ }") == .success("cube(1); sphere(1);"))
    }

    @Test func aDifferencesFirstChildAloneMayBeWrapped() {
        #expect(wrapping("difference() { |cube(9); sphere(1); }") == .success("cube(9);"))
        #expect(wrapping("difference() { x = 1; |cube(9); sphere(1); }") == .success("cube(9);"))
    }

    @Test func aDifferencesFirstChildWithOthersIsRefused() {
        #expect(wrapping("difference() { ⟨cube(9); cube(1);⟩ sphere(1); }") == .failure(.grouping(.firstOfDifference)))
    }

    /// A false `if` makes no child, so the next one may be the first.
    @Test func aRunAfterOnlyAMaybeChildIsRefused() {
        #expect(wrapping("difference() { if (a) cube(5); ⟨cube(9); sphere(1);⟩ }") == .failure(.grouping(.firstOfDifference)))
        #expect(wrapping("difference() { echo(1); |cube(9); sphere(1); }") == .failure(.grouping(.firstOfDifference)))
    }

    /// Wrapped, a statement that may make nothing makes an empty child, which would be the first.
    @Test func aMaybeChildFirstIsRefusedAlone() {
        #expect(wrapping("difference() { |if (a) cube(5); sphere(1); }") == .failure(.grouping(.firstOfDifference)))
        #expect(wrapping("difference() { ⟨%cube(5);⟩ sphere(1); }") == .failure(.grouping(.firstOfDifference)))
        #expect(wrapping("difference() { ⟨#cube(5);⟩ sphere(1); }") == .success("#cube(5);"))
    }

    /// The caret's opener is the call's, under the modifier, which stays outermost.
    @Test func theCaretBeforeAModifierWrapsWhatItModifies() {
        #expect(wrapping("difference() { |%cube(5); sphere(1); }") == .success("cube(5);"))
    }

    /// A bare block's statements are its parent's children.
    @Test func aBareBlockIsReadThrough() {
        #expect(wrapping("difference() { |{ cube(9); cube(1); } sphere(1); }") == .failure(.grouping(.firstOfDifference)))
        #expect(wrapping("difference() { { ⟨cube(9); cube(1);⟩ } sphere(1); }") == .failure(.grouping(.firstOfDifference)))
        #expect(wrapping("difference() { cube(9); { ⟨cube(1); cube(2);⟩ } }") == .success("cube(1); cube(2);"))
    }

    @Test(arguments: ["intersection", "minkowski"])
    func underACallTreatingChildrenApartOnlyOneCertainChild(_ name: String) {
        #expect(wrapping("\(name)() { ⟨cube(9); cube(1);⟩ sphere(1); }") == .failure(.grouping(.separates(name))))
        #expect(wrapping("\(name)() { cube(9); |cube(1); }") == .success("cube(1);"))
        #expect(wrapping("\(name)() { cube(9); |if (a) cube(1); }") == .failure(.grouping(.separates(name))))
    }

    /// It intersects every statement of every pass.
    @Test func intersectionForsBodyIsTreatedApart() {
        let loop = BuiltinNames.loopModule
        #expect(wrapping("\(loop) (i = [1:2]) { ⟨cube(i); sphere(i);⟩ }") == .failure(.grouping(.separates(loop))))
        #expect(wrapping("\(loop) (i = [1:2]) { |cube(i); sphere(i); }") == .success("cube(i);"))
    }

    @Test func aModuleReadingItsChildrenApartIsRespected() {
        let counts = "module m() { echo($children); children(); }\n"
        #expect(wrapping(counts + "m() { ⟨cube(1); cube(2);⟩ }") == .failure(.grouping(.separates("m"))))
        let indexes = "module m() { children(0); }\n"
        #expect(wrapping(indexes + "m() { ⟨cube(1); cube(2);⟩ }") == .failure(.grouping(.separates("m"))))
        let unions = "module m() { translate([1, 0, 0]) children(); }\n"
        #expect(wrapping(unions + "m() { ⟨cube(1); cube(2);⟩ }") == .success("cube(1); cube(2);"))
    }

    @Test func aModuleWhoseBodyCantBeSeenIsRefused() {
        #expect(wrapping("lib_part() { ⟨cube(1); cube(2);⟩ }") == .failure(.grouping(.separates("lib_part"))))
        #expect(wrapping("lib_part() { |cube(1); }") == .success("cube(1);"))
    }

    @Test func outsideAModuleCallAnythingGroups() {
        #expect(wrapping("module m() { ⟨cube(1); sphere(1);⟩ }") == .success("cube(1); sphere(1);"))
        #expect(wrapping("if (a) { ⟨cube(1); sphere(1);⟩ }") == .success("cube(1); sphere(1);"))
        #expect(wrapping("⟨cube(1); sphere(1);⟩") == .success("cube(1); sphere(1);"))
    }
}
