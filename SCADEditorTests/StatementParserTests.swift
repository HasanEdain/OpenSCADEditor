import Foundation
import Testing
@testable import SCADEditor

@Suite("Parser — statements, definitions and list comprehensions")
struct StatementParserTests {

    private func parse(_ text: String) -> SyntaxTree { Parser.parse(SourceText(text)) }
    private func shape(_ text: String) -> String { TreeShape.of(parse(text)) }

    // MARK: Every fixture

    /// Every fixture parses losslessly; all but the one written to be broken
    /// parse with no error or missing node.
    @Test func everyFixtureParses() throws {
        let files = Fixture.allURLs
        #expect(files.count > 100)
        for file in files {
            let tree = Parser.parse(SourceText(try String(contentsOf: file, encoding: .utf8)))
            #expect(tree.isLossless, "\(file.lastPathComponent)")
            let broken = file.lastPathComponent == "SyntaxError.scad"
            #expect(TreeShape.hasErrors(tree.root) == broken, "\(file.lastPathComponent)")
        }
    }

    // MARK: Statements

    @Test func readsAssignments() {
        #expect(shape("x = 1;") == "(assignment x = 1 ;)")
        #expect(shape("$fn = 20;") == "(assignment $fn = 20 ;)")
    }

    @Test func readsModuleCallsAndTheirChildren() {
        #expect(shape("cube(1);") == "(moduleCall cube (argumentList ( (argument 1) )) (emptyStatement ;))")
        #expect(shape("translate([1, 0, 0]) cube(1);").hasPrefix("(moduleCall translate"))
        #expect(shape("union() { cube(1); sphere(1); }").contains("(block { (moduleCall cube"))
        #expect(shape("intersection_for (i = [0:1]) cube(i);").hasPrefix("(moduleCall intersection_for"))
    }

    @Test func readsDefinitions() {
        #expect(shape("module m(a, b = 2) cube(a);").hasPrefix(
            "(moduleDefinition module m (parameterList ( (parameter a) , (parameter b = 2) ))"))
        #expect(shape("function f(x) = x * 2;")
                == "(functionDefinition function f (parameterList ( (parameter x) )) = (* x 2) ;)")
        #expect(shape("module outer() { module inner() cube(1); inner(); }").contains("(moduleDefinition module inner"))
    }

    /// As OpenSCAD 2026.10.31: a module definition may end the file without
    /// a body; nothing else may, and a module inside braces may not.
    @Test(arguments: [
        ("module m()", true), ("module m( x = 10)", true), ("module m() // note\n", true),
        ("cube(1);\nmodule m()\n", true), ("module a() module b()", true),
        ("{ module m() }", false), ("if (true)", false), ("translate([1, 0, 0])", false),
        ("function f() =", false), ("module a() if (true) module b()", false),
    ])
    func onlyAModuleMayEndTheFileWithoutABody(_ text: String, _ accepted: Bool) {
        #expect(parse(text).diagnostics.isEmpty == accepted, "\(text.debugDescription)")
    }

    /// As OpenSCAD 2026.10.31: a module's body is any statement but `use`;
    /// an `if`'s or a call's child is only a call or a block.
    @Test(arguments: [
        ("module a() x = 1;", true), ("module a() function f() = 1;", true),
        ("module a() module b() cube(1);", true), ("module a() include <x.scad>", true), ("module a() ;", true),
        ("module a() use <x.scad>", false), ("if (true) x = 1;", false),
        ("translate([1, 0, 0]) module b() cube(1);", false),
    ])
    func aModulesBodyIsAnyStatementButUse(_ text: String, _ accepted: Bool) {
        #expect(parse(text).diagnostics.isEmpty == accepted, "\(text.debugDescription)")
    }

    @Test func readsUseAndIncludeWithOrWithoutASemicolon() {
        #expect(shape("use <a.scad>") == "(useStatement use <a.scad>)")
        #expect(shape("include <a.scad>;") == "(includeStatement include <a.scad>) (emptyStatement ;)")
    }

    /// OpenSCAD 2026.10.31 takes `use` only at a file's own level, and
    /// `include` anywhere.
    @Test func useIsAStatementOnlyAtTheFileLevel() {
        for text in ["{ use <a.scad> }", "module m() { use <a.scad> }", "if (a) use <a.scad>"] {
            #expect(parse(text).diagnostics.map(\.message) == [Diagnostic.syntaxError], "\(text)")
        }
        #expect(parse("module m() { include <a.scad> }\nif (a) include <a.scad>").diagnostics.isEmpty)
    }

    @Test func readsIfAndElse() {
        #expect(shape("if (a) cube(1); else sphere(1);").contains("(elseClause else (moduleCall sphere"))
        #expect(shape("if (a) { } else if (b) { } else { }").contains("(elseClause else (ifStatement if"))
    }

    @Test func readsKeywordStatementsAndModifiers() {
        #expect(shape("for (i = [0:1], j = [0:1]) cube(i);").hasPrefix("(forStatement for (argumentList ( (argument i ="))
        #expect(shape("let (a = 3) echo(a);").hasPrefix("(letStatement let"))
        #expect(shape("assert(true) echo(1);").hasPrefix("(assertStatement assert"))
        #expect(shape("echo(\"x\");").hasPrefix("(echoStatement echo"))
        #expect(shape("!cube(1);").hasPrefix("(modifier ! (moduleCall cube"))
        #expect(shape("#%cube(1);").hasPrefix("(modifier # (modifier % (moduleCall"))
        #expect(shape("*sphere(1);").hasPrefix("(modifier * "))
    }

    @Test func readsEmptyStatementsAndBareBlocks() {
        #expect(shape(";;") == "(emptyStatement ;) (emptyStatement ;)")
        #expect(shape("{ }") == "(block { })")
        #expect(shape("") == "")
        #expect(!TreeShape.hasErrors(parse("").root))
    }

    // MARK: List comprehensions

    @Test(arguments: [
        ("[for (i = [0:3]) i]", "(vector [ (comprehensionFor for ( (argument i = (range [ 0 : 3 ])) ) i) ])"),
        ("[for (i = 0; i < 4; i = i + 1) i]", "(vector [ (comprehensionCFor for ( (argument i = 0) ; (< i 4) ; (argument i = (+ i 1)) ) i) ])"),
        ("[if (a) 1 else 2]", "(vector [ (comprehensionIf if ( a ) 1 else 2) ])"),
        ("[each v, 3]", "(vector [ (comprehensionEach each v) , 3 ])"),
        ("[let(s = 1) s]", "(vector [ (comprehensionLet let (argumentList ( (argument s = 1) )) s) ])"),
        ("[(for (i = [0:1]) i)]", "(vector [ (parenthesized ( (comprehensionFor for ( (argument i = (range [ 0 : 1 ])) ) i) )) ])"),
        ("[for (i = [0:2]) if (i > 0) let(s = i * i) s]", "(vector [ (comprehensionFor for ( (argument i = (range [ 0 : 2 ])) ) (comprehensionIf if ( (> i 0) ) (comprehensionLet let (argumentList ( (argument s = (* i i)) )) s))) ])"),
    ])
    func readsListComprehensions(_ text: String, _ expected: String) {
        let tree = Parser.parseExpression(SourceText(text))
        #expect(TreeShape.of(tree) == expected)
        #expect(tree.isLossless)
    }

    // MARK: Errors stay lossless

    @Test func anAssignmentCantBeAnUnbracedChild() {
        // OpenSCAD refuses `if (true) x = 2;`.
        let tree = parse("if (true) x = 2;")
        #expect(tree.isLossless)
        #expect(TreeShape.hasErrors(tree.root))
    }

    @Test func brokenStatementsStayLossless() {
        for text in ["x = 1", "cube(1", "module m(", "function f(x) = ;", "use", "if (a", "{ cube(1);", "}", "= 3;", "[for (i"] {
            let tree = parse(text)
            #expect(tree.isLossless, "\(text)")
            #expect(TreeShape.hasErrors(tree.root), "\(text)")
        }
    }
}
