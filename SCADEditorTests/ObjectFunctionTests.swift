import Foundation
import Testing
@testable import SCADEditor

/// `object()` and `has_key()` under `object-function`, against OpenSCAD
/// 2026.10.31's echoes and warnings (checked by running it).
struct ObjectFunctionTests {

    private static let features: Set<String> = ["object-function"]
    private static let entryRule = "In an unnamed list, entries must be [key,value] to set or [key] to delete. "
        + "The key must be <string>."

    /// What `echo(<expression>)` prints, and its warnings' messages.
    private static func echo(_ expression: String,
                             features: Set<String> = features) async -> (echo: String?, warnings: [String]) {
        let evaluation = await Evaluation.run(Parser.parse(SourceText("echo(\(expression));\n")), features: features)
        return (evaluation.echoes.first?.text, evaluation.diagnostics.map(\.message))
    }

    // MARK: object()

    @Test(arguments: [
        ("object()", "{ }"),
        ("object(a=1, b=\"x\")", "{ a = 1; b = \"x\"; }"),
        ("object(b=1, a=2)", "{ b = 1; a = 2; }"),
        ("object(a=1, b=2, a=3)", "{ a = 3; b = 2; }"),
        ("object([[\"a\",1],[\"b\",2]], c=3)", "{ a = 1; b = 2; c = 3; }"),
        ("object(c=3, [[\"a\",1]])", "{ c = 3; a = 1; }"),
        ("object(object(a=1,b=2), a=9)", "{ a = 9; b = 2; }"),
        ("object(object(a=1), object(b=2))", "{ a = 1; b = 2; }"),
        ("object([[\"a\",1]], [[\"b\",2]])", "{ a = 1; b = 2; }"),
        ("object([[\"a\",1],[\"a\",2]])", "{ a = 2; }"),
        ("object(a=undef)", "{ a = undef; }"),
        ("object([])", "{ }"),
        ("object([[\"a\"]])", "{ }"),
        ("object([[\"a\",1],[\"b\",2],[\"a\"]])", "{ b = 2; }"),
        ("object([[\"a\",1],[\"b\",2],[\"a\"],[\"a\",3]])", "{ b = 2; a = 3; }"),
        ("object(object(a=1,b=2), [[\"a\"]], a=5)", "{ b = 2; a = 5; }"),
        ("object(x=undef, [[\"x\"]])", "{ }"),
        ("object([[\"\",1]])", "{  = 1; }"),
        ("object([[\"é\",1],[\"$x\",2],[\"1 2\",3]])", "{ é = 1; $x = 2; 1 2 = 3; }"),
    ])
    func objectBuildsItsMembersInOrder(_ expression: String, _ echoed: String) async {
        let result = await Self.echo(expression)
        #expect(result.echo == echoed)
        #expect(result.warnings.isEmpty)
    }

    @Test(arguments: [
        ("object(5)", "object(Argument 0 <number>) An unnamed argument must be either <object> or <list>, it is <number>. "),
        ("object(\"a\")", "object(Argument 0 <string>) An unnamed argument must be either <object> or <list>, it is <string>. "),
        ("object(undef)", "object(Argument 0 <undefined>) An unnamed argument must be either <object> or <list>, it is <undefined>. "),
        ("object([1:3])", "object(Argument 0 <range>) An unnamed argument must be either <object> or <list>, it is <range>. "),
        ("object(true)", "object(Argument 0 <bool>) An unnamed argument must be either <object> or <list>, it is <bool>. "),
        ("object(a=1, 5)", "object(Argument 1 <number>) An unnamed argument must be either <object> or <list>, it is <number>. "),
        ("object([[\"a\",1]], 5, \"x\")", "object(Argument 1 <number>) An unnamed argument must be either <object> or <list>, it is <number>. "),
        ("object([[\"a\",1], 5, [\"b\",2]])", "object( Argument 0 [Element 1 <number>] ) Entry type is not a list, it is <number>. \(entryRule)"),
        ("object([object(a=1)])", "object( Argument 0 [Element 0 <object>] ) Entry type is not a list, it is <object>. \(entryRule)"),
        ("object(a=1, [[\"b\",2]], [5])", "object( Argument 2 [Element 0 <number>] ) Entry type is not a list, it is <number>. \(entryRule)"),
        ("object([[]])", "object(Argument 0 [Element 0 []]) Entry is empty. \(entryRule)"),
        ("object([[\"a\",1,2]])", "object(Argument 0 [Element 0 [...]]) Entry length is 3, must be 1 [key] or 2 [key,value]. \(entryRule)"),
        ("object([[5,1,2]])", "object(Argument 0 [Element 0 [...]]) Entry length is 3, must be 1 [key] or 2 [key,value]. \(entryRule)"),
        ("object([[1,2]])", "object(Argument 0 [Element 0 [<number>,value]]) The key of the entry is not <string> but <number>. \(entryRule)"),
        ("object([[[1],1]])", "object(Argument 0 [Element 0 [<vector>,value]]) The key of the entry is not <string> but <vector>. \(entryRule)"),
        ("object([[\"a\",1]],[[5]])", "object(Argument 1 [Element 0 [<number>]]) The key of the entry is not <string> but <number>. \(entryRule)"),
    ])
    func objectStopsAtWhatItCantTake(_ expression: String, _ warning: String) async {
        let result = await Self.echo(expression)
        #expect(result.echo == "undef")
        #expect(result.warnings == [warning])
    }

    // MARK: has_key()

    @Test(arguments: [
        ("has_key(object(a=1), \"a\")", "true"),
        ("has_key(object(a=1), \"b\")", "false"),
        ("has_key(object(a=undef), \"a\")", "true"),
        ("has_key(object(), \"\")", "false"),
        ("has_key(object([[\"a\",1],[\"a\"]]), \"a\")", "false"),
        // A built-in's names are ignored: arguments count by their order.
        ("has_key(object(a=1), key=\"a\")", "true"),
    ])
    func hasKeyAsksForAMember(_ expression: String, _ echoed: String) async {
        let result = await Self.echo(expression)
        #expect(result.echo == echoed)
        #expect(result.warnings.isEmpty)
    }

    @Test(arguments: [
        ("has_key(object(a=1))", ["has_key() number of parameters does not match: expected 2, found 1"]),
        ("has_key()", ["has_key() number of parameters does not match: expected 2, found 0"]),
        ("has_key(object(a=1), \"a\", 3)", ["has_key() number of parameters does not match: expected 2, found 3"]),
        ("has_key(object(a=1), 5)", ["has_key() parameter could not be converted: argument 1: expected string, found number (5)"]),
        ("has_key([1], \"a\")", ["has_key() parameter could not be converted: argument 0: expected object, found vector ([1])"]),
        ("has_key(key=\"a\", o=object(a=1))", ["has_key() parameter could not be converted: argument 0: expected object, found string (\"a\")"]),
        ("has_key(undef, undef)", ["has_key() parameter could not be converted: argument 0: expected object, found undefined (undef)"]),
        ("has_key(5, undef)", ["has_key() parameter could not be converted: argument 0: expected object, found number (5)"]),
        ("has_key(object(), undef)", ["has_key() parameter could not be converted: argument 1: expected string, found undefined (undef)"]),
    ])
    func hasKeyWarnsOfWhatItCantTake(_ expression: String, _ warnings: [String]) async {
        let result = await Self.echo(expression)
        #expect(result.echo == "undef")
        #expect(result.warnings == warnings)
    }

    // MARK: Reading

    @Test func anObjectsMembersAreReadByName() async {
        let result = await Self.echo("let(o = object(a=1, b=[1,2])) [o.a, o[\"b\"], o.c, len(o), [for (k = o) k]]")
        #expect(result.echo == "[1, [1, 2], undef, 2, [\"a\", \"b\"]]")
    }
}
