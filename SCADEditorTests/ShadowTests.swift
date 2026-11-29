import Testing
@testable import SCADEditor

/// Variables that hide one visible just outside their scope.
@Suite("Shadows — inner variables hiding outer ones")
struct ShadowTests {

    private func shadows(_ text: String) -> [Shadow] {
        ScopeResolution(Parser.parse(SourceText(text))).shadows()
    }

    @Test func aParameterHidesAnOuterVariable() {
        let found = shadows("r = 1;\nmodule m(r) { cube(r); }\nm(2);\n")
        #expect(found.count == 1)
        #expect(found.first?.inner.kind == .parameter)
        #expect(found.first?.inner.name == "r")
        #expect(found.first?.outer.range.start.utf8 == 0)
        #expect(found.first?.readsOuter == false)
    }

    @Test func anInnerAssignmentHidesAnOuterVariable() {
        let found = shadows("w = 2;\nmodule m() { w = 3; cube(w); }\nm();\n")
        #expect(found.map(\.inner.kind) == [.assignment])
    }

    @Test func aLoopVariableHidesAnOuterVariable() {
        let found = shadows("i = 0;\nfor (i = [0 : 2]) cube(i);\n")
        #expect(found.map(\.inner.kind) == [.loopVariable])
        #expect(found.first?.readsOuter == false)
    }

    @Test func aLetMadeFromTheNameItHidesReadsTheOuter() {
        let found = shadows("x = 1;\ny = let(x = x + 1) x;\necho(y);\n")
        #expect(found.map(\.inner.kind) == [.letVariable])
        #expect(found.first?.readsOuter == true)
    }

    @Test func aParameterDefaultFromTheOuterReadsIt() {
        let found = shadows("r = 1;\nmodule m(r = r) { cube(r); }\nm();\n")
        // OpenSCAD evaluates the default outside: `m()` echoes the outer 1.
        #expect(found.first?.readsOuter == true)
        #expect(shadows("r = 1;\nfunction f(r = r) = r;\necho(f());\n").first?.readsOuter == true)
    }

    @Test func anInnerParameterHidesAnOuterOne() {
        let found = shadows("module a(s) { module b(s) { cube(s); } b(s); }\na(1);\n")
        #expect(found.map(\.inner.kind) == [.parameter])
        #expect(found.first?.inner.nameRange.start.utf8 == 23)                      // b's `s`
    }

    @Test func dollarVariablesAreNeverShadows() {
        #expect(shadows("$fn = 8;\nmodule m() { $fn = 16; sphere(1); }\nm();\n").isEmpty)
    }

    @Test func differentNamesAndOneScopeHaveNone() {
        #expect(shadows("a = 1;\nmodule m(b) { cube(b); }\nm(a);\n").isEmpty)
        #expect(shadows("a = 1;\na = 2;\necho(a);\n").isEmpty)                       // an overwrite, not a shadow
        #expect(shadows("").isEmpty)
    }

    @Test func aFunctionOrModuleOfTheNameIsntAShadow() {
        // Variables, functions and modules are separate namespaces.
        #expect(shadows("function f() = 1;\nmodule m(f) { cube(f); }\nm(1);\n").isEmpty)
    }

    @Test func nonASCIINamesAreFound() {
        let found = shadows("é = 1;\nmodule m(é) { cube(é); }\nm(2);\n")
        #expect(found.map(\.inner.name) == ["é"])
    }

    @Test func shadowsComeInTheOrderOfTheInnerBindings() {
        let found = shadows("a = 1; b = 2;\nmodule m(b, a) { cube(a + b); }\nm(1, 2);\n")
        #expect(found.map(\.inner.name) == ["b", "a"])
    }
}
