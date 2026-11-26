import Foundation
import Testing
@testable import SCADEditor

/// Each rule as OpenSCAD 2026.10.31 showed it, by running it: the use of
/// `name` (its `occurrence`-th, from 0) resolves to the definition on
/// `line`, or to nothing.
@Suite("Scope rules — the order rule, namespaces and scopes")
struct ScopeRuleTests {

    /// The line of the definition the `occurrence`-th use of `name` resolves
    /// to; 0 for `.dynamic`, -1 for `.unresolved`.
    private func target(_ text: String, _ name: String, _ occurrence: Int = 0,
                        _ namespace: Namespace? = nil) throws -> Int {
        let source = SourceText(text)
        let resolution = ScopeResolution(Parser.parse(source))
        let uses = resolution.uses.filter { $0.name == name && (namespace == nil || $0.namespace == namespace) }
            .sorted { $0.range.start < $1.range.start }
        let found = try #require(occurrence < uses.count ? uses[occurrence] : nil, "no use \(occurrence) of \(name)")
        switch found.resolution {
        case .binding(let location): return try #require(source.position(of: location.range.start)?.line)
        case .dynamic: return 0
        case .unresolved: return -1
        }
    }

    @Test func aStatementSeesAVariableAssignedLater() throws {
        #expect(try target("echo(x);\nx = 1;", "x") == 2)
    }

    @Test func aRightHandSideSeesOnlyVariablesFirstAssignedBefore() throws {
        // `a = b; b = 2;` is "unknown variable b".
        #expect(try target("a = b;\nb = 2;", "b") == -1)
        // `b = 1; a = b; b = 2;` reads b, whose last assignment wins.
        #expect(try target("b = 1;\na = b;\nb = 2;", "b") == 3)
        // In a module, `a = y; y = 7;` reads the outer y.
        #expect(try target("y = 5;\nmodule m() {\n a = y;\n y = 7;\n}", "y") == 1)
    }

    @Test func anAssignmentsOwnNameReadsTheOuterScope() throws {
        #expect(try target("x = x + 1;", "x") == -1)
        #expect(try target("y = 5;\nmodule m() {\n y = y + 1;\n}", "y") == 1)
        #expect(try target("module m(v) {\n v = v * 2;\n}", "v") == 1)
    }

    @Test func aBareBlockMakesNoScope() throws {
        #expect(try target("x = 1;\n{ x = 2; }\necho(x);", "x") == 2)
        #expect(try target("x = 1;\ntranslate([0, 0, 0]) { x = 2; }\necho(x);", "x") == 1)
    }

    @Test func theThreeNamespacesDontClash() throws {
        let text = "f = 3;\nfunction f(x) = 10;\necho(f, f(0));"
        #expect(try target(text, "f", 0, .variable) == 1)
        #expect(try target(text, "f", 0, .function) == 2)
        #expect(try target("module m() cube(1);\nm = 5;\nm();\necho(m);", "m", 0, .module) == 1)
    }

    @Test func aCallPrefersAFunctionToAVariableHoldingOne() throws {
        #expect(try target("function f(x) = 1;\nf = function(x) 2;\necho(f(0));", "f", 0, .function) == 1)
        #expect(try target("g = function(x) x * 2;\necho(g(4));", "g", 0, .variable) == 1)
    }

    @Test func defaultsSeeTheDefinitionsScopeNotTheOtherParameters() throws {
        #expect(try target("function f(a, b = a) = b;", "a") == -1)
        #expect(try target("module m(a = k) echo(a);\nk = 9;", "k") == 2)
    }

    @Test func aFunctionBodySeesItsWholeScope() throws {
        #expect(try target("a = 1;\nf = function() a;\na = 2;", "a") == 3)
        #expect(try target("function f() = g();\nfunction g() = 4;", "g") == 2)
    }

    @Test func nestedModulesAreVisibleOnlyInside() throws {
        let text = "module outer() {\n module inner() cube(1);\n inner();\n}\ninner();"
        #expect(try target(text, "inner", 0, .module) == 2)
        #expect(try target(text, "inner", 1, .module) == -1)
    }

    @Test func letBindsInOrderAndRebindsFromOutside() throws {
        #expect(try target("x = let(a = 2, b = a + 1) a * b;", "a", 0) == 1)
        #expect(try target("i = 3;\nv = [for (i = [0:1]) let(i = i + 5) i];", "i", 1) == 2)
    }

    /// A module call's children run inside the module, so a `$` use there
    /// is the call's, not the scope it is written in.
    @Test func aDollarUseInACallsChildrenIsDynamic() throws {
        #expect(try target("$fn = 20;\nm() echo($fn);", "$fn") == 0)
        #expect(try target("$fn = 20;\ntranslate([1, 0, 0]) { echo($fn); }", "$fn") == 0)
        #expect(try target("m() { $fn = 3; echo($fn); }", "$fn") == 1)
        #expect(try target("$fn = 20;\nfor (i = [0:1]) echo($fn);", "$fn") == 1)
    }

    @Test func aNamedArgumentResolvesToTheParameter() throws {
        #expect(try target("module m(size) cube(size);\nm(size = 2);", "size", 1) == 1)
        // A built-in's named arguments aren't uses.
        let builtin = ScopeResolution(Parser.parse(SourceText("cube(size = 2);")))
        #expect(!builtin.uses.contains { $0.name == "size" })
    }

    @Test func overwrittenAssignmentsAreGroupedUnderTheWinner() throws {
        let source = SourceText("x = 1;\ny = 0;\nx = 2;")
        let resolution = ScopeResolution(Parser.parse(source))
        let groups = resolution.assignmentGroups.values.filter { $0.count > 1 }
        #expect(groups.count == 1)
        #expect(groups.first?.compactMap { source.position(of: $0.range.start)?.line } == [1, 3])
    }
}
