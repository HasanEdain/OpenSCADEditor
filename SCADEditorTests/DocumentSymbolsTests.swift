import Foundation
import Testing
@testable import SCADEditor

/// A file's own definitions, for the symbol menu.
@Suite("Document symbols — the file's definitions, in order")
struct DocumentSymbolsTests {

    private static let text = """
        x = 1;
        module a() {
          module b() {}
          function f() = 1;
          y = 2;
        }
        function g() = 3;
        { z = 4; }
        include <lib.scad>
        cube(x);

        """

    private func symbols(_ text: String = Self.text) -> [DocumentSymbol] {
        DocumentSymbols.symbols(in: Parser.parse(SourceText(text)))
    }

    @Test func topLevelDefinitionsAndThoseInModulesInFileOrder() {
        let found = symbols()
        #expect(found.map(\.name) == ["x", "a", "b", "f", "g", "z"])
        #expect(found.map(\.kind) == [.variable, .module, .module, .function, .function, .variable])
        #expect(found.map(\.depth) == [0, 0, 1, 1, 0, 0])
    }

    @Test func aVariableInsideAModuleIsntListed() {
        #expect(!symbols().contains { $0.name == "y" })
    }

    @Test func theNameRangeIsTheName() {
        let source = SourceText(Self.text)
        for symbol in symbols() { #expect(source.string(in: symbol.nameRange) == symbol.name) }
    }

    @Test func anEmptyFileHasNone() {
        #expect(symbols("").isEmpty)
        #expect(symbols("// only a comment\ncube(1);").isEmpty)
    }

    @Test func theCaretIsInTheInnermostDefinitionHoldingIt() {
        let found = symbols()
        let text = Self.text as NSString
        func at(_ marker: String) -> String? {
            let offset = SourceOffset(utf8: (text.substring(to: text.range(of: marker).location) as String).utf8.count)
            return DocumentSymbols.innermost(at: offset, in: found)?.name
        }
        #expect(at("{}") == "b")
        #expect(at("y = 2") == "a")
        #expect(at("= 1;\nmodule") == "x")
        #expect(at("cube(x)") == nil)
    }
}
