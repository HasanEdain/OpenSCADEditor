import Foundation
import Testing
@testable import SCADEditor

/// The warnings and deprecations about names, each case as OpenSCAD
/// 2026.10.31 reported it when run: its message and its line.
@Suite("Scope warnings — OpenSCAD's messages, on its lines")
struct ScopeWarningTests {

    private func warnings(_ text: String) -> [String] {
        let tree = Parser.parse(SourceText(text))
        return ScopeResolution(tree).warnings(in: tree).map { "\($0.line): \($0.message)" }
    }

    @Test func eachLaterAssignmentCitesTheFirst() {
        #expect(warnings("a = 1;\nb = 0;\na = 2;\na = 3;") == [
            "3: \"a\" was assigned on line 1 but was overwritten",
            "4: \"a\" was assigned on line 1 but was overwritten",
        ])
    }

    @Test func anOverwriteInAModuleNeverCalledIsStillReported() {
        #expect(warnings("module m() {\n x = 1;\n x = 2;\n}") == [
            "3: \"x\" was assigned on line 2 but was overwritten",
        ])
    }

    @Test func assignmentsInDifferentScopesArentOverwrites() {
        #expect(warnings("x = 1;\nmodule m() { x = 2; }\nfunction f() = 1;\nfunction f() = 2;").isEmpty)
    }

    @Test func unknownNamesAreQuotedAsOpenSCADQuotesThem() {
        #expect(warnings("echo(u);") == ["1: Ignoring unknown variable \"u\""])
        #expect(warnings("echo(f(1));") == ["1: Ignoring unknown function 'f'"])
        #expect(warnings("m();") == ["1: Ignoring unknown module 'm'"])
    }

    @Test func builtInNamesArentUnknown() {
        #expect(warnings("echo($fn, $preview, sin(1));\ncube(1);").isEmpty)
        #expect(warnings("intersection_for (a = [0, 1]) cube(a + 1);").isEmpty)
    }

    @Test func isUndefTestsANameWithoutAWarning() {
        #expect(warnings("echo(is_undef(u));").isEmpty)
        #expect(warnings("echo(is_undef(u + 1));") == ["1: Ignoring unknown variable \"u\""])
    }

    @Test func childrenCountIsUnknownOnlyOutsideAModule() {
        #expect(warnings("echo($children);") == ["1: Ignoring unknown variable \"$children\""])
        #expect(warnings("module m() echo($children);\nm();").isEmpty)
    }

    /// A library may supply the name; until the editor reads libraries, it
    /// says nothing (OpenSCAD warns only when the library lacks it).
    @Test func aLibraryMaySupplyAName() {
        #expect(warnings("use <lib.scad>\nm();\necho(f(1));").isEmpty)
        #expect(warnings("use <lib.scad>\necho(v);") == ["2: Ignoring unknown variable \"v\""])
        #expect(warnings("include <lib.scad>\necho(v);\nm();").isEmpty)
    }

    @Test func aNameStartingWithADigitIsDeprecatedWhereverItAppears() {
        let message = { (name: String) in
            "Variable names starting with digits (\"\(name)\") will be removed in future releases."
        }
        #expect(warnings("2abc = 1;\necho(2abc);\nmodule 3m() cube(1);\n3m();") == [
            "1: " + message("2abc"), "2: " + message("2abc"), "3: " + message("3m"), "4: " + message("3m"),
        ])
    }

    @Test func aCleanFileHasNoWarnings() {
        #expect(warnings("").isEmpty)
        #expect(warnings("w = 2;\nmodule part(s = w) cube(s);\npart();").isEmpty)
    }
}
