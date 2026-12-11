import Foundation
import Testing
@testable import SCADEditor

/// Statements and module calls, each rule as OpenSCAD 2026.10.31 showed it
/// by running it. Each program passes only if every assert in it holds, so
/// a rule that breaks shows as a failed assert on its line. Warnings are
/// `EvaluationWarningTests`' business, so they aren't counted here.
@Suite("Statements — modules, children and control flow as OpenSCAD runs them")
struct StatementTests {

    private func holds(_ program: String, sourceLocation: SourceLocation = #_sourceLocation) async {
        #expect(await Evaluate.errors(program).isEmpty, sourceLocation: sourceLocation)
    }

    @Test func assertsInBodiesRun() async {
        #expect(await Evaluate.diagnostics("module m() assert(false);\nm();") == ["1: Assertion 'false' failed"])
        #expect(await Evaluate.diagnostics("for (i = [0:2]) assert(i < 2);") == ["1: Assertion '(i < 2)' failed"])
        #expect(await Evaluate.diagnostics("module m() assert(false);").isEmpty)
        #expect(await Evaluate.diagnostics("if (false) assert(false);").isEmpty)
    }

    @Test func modulesBindArgumentsAsFunctionsDo() async {
        await holds("module m(a, b = 2) { assert(a == 1); assert(b == 2); assert($c == 3); }\nm(1, $c = 3);")
        await holds("module m(a, b = 2) { assert(a == 4); assert(b == 5); assert(is_undef($c)); }\nm(b = 5, a = 4);")
        await holds("k = 9;\nmodule m(a = k) assert(a == 9);\nm();")
    }

    @Test func dollarVariablesPassToChildrenFromTheModule() async {
        await holds("module m() { $fn = 5; children(); }\nm() assert($fn == 5);")
        await holds("$fn = 20;\nmodule m() { $fn = 5; children(); }\nm() assert($fn == 5);\nassert($fn == 20);")
        await holds("module m() children();\nm($fn = 7) assert($fn == 7);")
        await holds("translate($fn = 9) assert($fn == 9);")
    }

    @Test func childrenSeeWhereTheyWereWritten() async {
        await holds("module m() { x = 5; children(); }\nx = 1;\nm() assert(x == 1);")
        await holds("module m() { x = 1; children(); }\nm() { y = 2; assert(y == 2); }")
        await holds("module m() children();\nmodule n() m() children();\nn() assert(true);")
    }

    @Test func childrenCountsWhatInstantiates() async {
        let m = "module m(n) assert($children == n);\n"
        await holds(m + "m(0);\nm(1) cube(1);\nm(2) { cube(1); sphere(1); }\nm(2) { { cube(1); sphere(1); } }")
        await holds(m + "m(1) { x = 1; cube(1); }\nm(1) for (i = [0:2]) cube(1);\nm(1) { *cube(1); sphere(1); }")
        await holds(m + "m(1) { if (false) cube(1); }\nm(0) ;\nm(0) { ; }\nm(0) { x = 1; }\nm(0) { *cube(1); }")
        await holds(m + "m(3) { echo(\"a\"); assert(true); let(a = 1) cube(1); }\nm(2) { #cube(1); !sphere(1); }")
    }

    @Test func childrenRunsTheChildrenItIsAskedFor() async {
        let picks = """
        module m(index, expected) {
            assert(len([for (i = [0:$children - 1]) i]) == expected);
            children(index);
        }
        """
        await holds(picks + "\nm(1, 3) { assert(false); assert(true); assert(false); }")
        await holds(picks + "\nm([0, 2], 3) { assert(true); assert(false); assert(true); }")
        await holds(picks + "\nm([0:1], 3) { assert(true); assert(true); assert(false); }")
        await holds(picks + "\nm(0.7, 2) { assert(true); assert(false); }")
        await holds(picks + "\nm(5, 2) { assert(false); assert(false); }")
        await holds(picks + "\nm(-1, 2) { assert(false); assert(false); }")
        await holds(picks + "\nm(\"a\", 2) { assert(false); assert(false); }")
        await holds("children();")
    }

    @Test func parentModulesNameTheModuleStack() async {
        let modules = """
        module a() b();
        module b() {
            assert($parent_modules == 2);
            assert(parent_module(0) == "b");
            assert(parent_module() == "a");
            assert(parent_module(1) == "a");
            assert(is_undef(parent_module(2)));
        }
        """
        await holds(modules + "\na();\ntranslate([0, 0, 0]) a();")
        await holds("function f() = parent_module(0);\nmodule m() { assert(f() == \"m\"); assert($parent_modules == 1); }\nm();")
        // The default is the caller of the innermost module, even read through a function.
        await holds("function f() = parent_module();\nmodule d() assert(f() == \"e\");\nmodule e() d();\ne();")
        await holds("module c() assert(is_undef(parent_module()));\nc();")
        await holds("assert(is_undef(parent_module(0)));\nassert(is_undef($parent_modules));\nassert(is_undef($children));")
    }

    @Test func controlFlowRunsItsChildren() async {
        await holds("n = [for (i = [0:2], j = [0:1]) 0];\nassert(len(n) == 6);")
        await holds("if (true) assert(true); else assert(false);\nif (0) assert(false); else assert(true);")
        await holds("if (undef) assert(false);")
        await holds("let (a = 1, b = a + 1) assert(b == 2);")
        await holds("assert(true) assert(true);\necho(\"e\") assert(true);")
        await holds("intersection_for (i = [0:1]) assert(i < 2);")
        await holds("translate([1, 0, 0]) { x = 2; assert(x == 2); }\nx = 1;\nassert(x == 1);")
    }

    @Test func aDisabledStatementDoesntRun() async {
        await holds("* assert(false);\n! assert(true);\n# assert(true);\n% assert(true);")
    }

    @Test func anUnknownModuleRunsNothing() async {
        await holds("nope(assert(false)) assert(false);")
    }

    @Test func theFirstErrorStopsEverything() async {
        #expect(await Evaluate.diagnostics("assert(true);\nassert(false);\nassert(1 == 2);")
                == ["2: Assertion 'false' failed"])
    }

    @Test func moduleRecursionPastTheLimitIsAnError() async {
        #expect(await Evaluate.diagnostics("module m(n) m(n + 1);\nm(0);") == ["1: Recursion detected calling module 'm'"])
        await holds("module m(n) { if (n > 0) m(n - 1); else assert(n == 0); }\nm(5000);")
    }
}
