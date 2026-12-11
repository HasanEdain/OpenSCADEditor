import Foundation
import Testing
@testable import SCADEditor

/// Objects as OpenSCAD 2026.10.31 has them (probed through `import()` and
/// `object()`): built here directly, since stock OpenSCAD can't make one,
/// and bound as `$` variables for the expression under test.
@Suite("Evaluation — objects")
struct ObjectValueTests {

    /// `{ b = 2; a = [1, { c = undef; }]; }`, in that order.
    private static let nested = ObjectValue([
        ("b", .number(2)),
        ("a", .vector([.number(1), .object(ObjectValue([("c", .undef)]))])),
    ])
    private static let small = ObjectValue([("a", .number(1))])

    /// `expression`'s value as `echo` writes it, and the warnings on the way,
    /// with `$o` the nested object, `$a` `{ a = 1; }` and `$e` the empty one.
    private func run(_ expression: String) -> (echoed: String?, warnings: [String]) {
        let tree = Parser.parse(SourceText("v = " + expression + ";\n"))
        let evaluator = Evaluator(tree, resolution: ScopeResolution(tree), preview: true)
        evaluator.root.setSpecial(.object(Self.nested), name: "$o")
        evaluator.root.setSpecial(.object(Self.small), name: "$a")
        evaluator.root.setSpecial(.object(.empty), name: "$e")
        guard evaluator.run() == nil,
              let name = tree.root.nodes.first(where: { $0.kind == .assignment })?.significantTokens.first
        else { return (nil, []) }
        return (evaluator.root.value(for: evaluator.at(name))?.echoed, evaluator.warnings.map(\.message))
    }

    private func echoed(_ expression: String) -> String? { run(expression).echoed }

    // MARK: Building

    @Test func membersKeepTheirOrder() {
        #expect(Self.nested.names == ["b", "a"])
    }

    @Test func aRepeatedNameKeepsItsFirstPlaceAndTakesItsLastValue() {
        let object = ObjectValue([("a", .number(1)), ("b", .number(0)), ("a", .number(2))])
        #expect(object.echoed == "{ a = 2; b = 0; }")
    }

    // MARK: Printing

    @Test func echoAndStrWriteItAsOpenSCADDoes() {
        #expect(echoed("$o") == "{ b = 2; a = [1, { c = undef; }]; }")
        #expect(echoed("str($a)") == "\"{ a = 1; }\"")
        #expect(echoed("str($a, 1)") == "\"{ a = 1; }1\"")
        #expect(echoed("$e") == "{ }")
    }

    @Test func aStringMemberIsQuotedNotEscaped() {
        let object = ObjectValue([("t", .string("q\"é"))])
        #expect(object.echoed == "{ t = \"q\"é\"; }")
    }

    // MARK: Reading members

    @Test func aMemberIsReadByDotOrByAString() {
        #expect(echoed("$o.b") == "2")
        #expect(echoed("$o[\"a\"][1]") == "{ c = undef; }")
        #expect(echoed("$o.a[1].c") == "undef")
    }

    @Test func whatIsntAMemberIsUndefWithoutAWarning() {
        for expression in ["$o.missing", "$o[0]", "$o[undef]", "$o[true]", "$o[[\"b\"]]", "$o.x.y", "$e.x"] {
            let result = run(expression)
            #expect(result.echoed == "undef", "\(expression)")
            #expect(result.warnings.isEmpty, "\(expression)")
        }
    }

    @Test func aVectorStillHasXYZ() {
        #expect(echoed("[1, 2, 3].x") == "1")
        #expect(echoed("[1, 2, 3].w") == "undef")
    }

    // MARK: Stepping through

    @Test func forStepsThroughItsNamesButEachTakesItWhole() {
        #expect(echoed("[for (k = $o) k]") == "[\"b\", \"a\"]")
        #expect(echoed("[for (k = $e) k]") == "[]")
        #expect(echoed("[each $a]") == "[{ a = 1; }]")
    }

    @Test func lenCountsItsMembers() {
        #expect(echoed("len($o)") == "2")
        #expect(echoed("len($e)") == "0")
    }

    @Test func concatTakesItAsOneElement() {
        #expect(echoed("concat($a, 1)") == "[{ a = 1; }, 1]")
    }

    // MARK: Tests and comparisons

    @Test func onlyAnEmptyObjectIsFalse() {
        #expect(echoed("$a ? 1 : 0") == "1")
        #expect(echoed("$e ? 1 : 0") == "0")
        #expect(echoed("!$a") == "false")
    }

    @Test func isObjectKnowsIt() {
        #expect(echoed("[is_object($a), is_object($e), is_object(1), is_list($a)]") == "[true, true, false, false]")
    }

    @Test func equalityIsByContentInOrder() {
        #expect(echoed("$a == $a") == "true")
        #expect(echoed("$o == $a") == "false")
        #expect(echoed("[$a] == [$a]") == "true")
        #expect(echoed("$a != 1") == "true")
        let reordered = ObjectValue([("a", .vector([.number(1), .object(ObjectValue([("c", .undef)]))])), ("b", .number(2))])
        #expect(!Value.object(Self.nested).equals(.object(reordered)))
        #expect(Value.object(Self.small).equals(.object(ObjectValue([("a", .number(1.0))]))))
    }

    @Test func otherOperatorsWarnAsOpenSCADDoes() {
        #expect(run("$a > 1").warnings == ["undefined operation (object > number)"])
        #expect(run("$a <= $a").warnings == ["operation undefined (object <= object)"])
        #expect(run("$a * 2").warnings == ["undefined operation (object * number)"])
        #expect(run("$a / $a").warnings == ["undefined operation (object / object)"])
        #expect(run("$a % 2").warnings == ["undefined operation (object % number)"])
        #expect(run("-$a").warnings == ["undefined operation (-object)"])
        #expect(run("$a + 1").echoed == "undef")
    }

    @Test func aBuiltinWantingANumberSaysItFoundAnObject() {
        #expect(run("min($a)").warnings
                == ["min() parameter could not be converted: argument 0: expected number, found object ({ a = 1; })"])
    }

    @Test func undefStillComparesWithItsOwnWording() {
        #expect(run("undef < undef").warnings == ["operation undefined (undefined < undefined)"])
    }

    @Test func itHasNoLiteral() {
        #expect(Value.object(Self.small).literalText == nil)
    }
}
