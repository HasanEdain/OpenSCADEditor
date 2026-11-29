import Foundation
import Testing
@testable import SCADEditor

/// What the completion list offers at the caret (`‸`): the names visible
/// there in the namespaces the place allows, and the built-ins for it.
@Suite("Completion candidates — what the list offers, in order")
struct CompletionCandidatesTests {

    /// The items offered at `‸`, the text analysed as `analysed` (the same
    /// text, without the caret, unless given).
    private func items(_ marked: String, analysed: String? = nil) throws -> [CompletionItem] {
        let text = marked.replacingOccurrences(of: "‸", with: "")
        let caret = marked[..<(try #require(marked.range(of: "‸"))).lowerBound].utf16.count
        let current = SourceText(text)
        let context = try #require(CompletionContext.at(caret, in: LiveTokens(current)))
        return CompletionCandidates.items(for: context, analysis: DocumentAnalysis(analysed ?? text), current: current)
    }

    private func names(_ marked: String, analysed: String? = nil) throws -> [String] {
        try items(marked, analysed: analysed).map(\.name)
    }

    @Test func aStatementOffersModulesAndVariablesYoursFirst() throws {
        let offered = try names("module cup() {}\ncount = 1;\nfunction cube2() = 1;\ncu‸")
        #expect(offered.prefix(1) == ["cup"])
        #expect(offered.contains("cube") && !offered.contains("cylinder"))                     // matched by "cu"
        #expect(!offered.contains("cube2"))                                       // a function isn't a statement
        let v1 = try names("module cup() {}\ncount = 1;\nco‸")
        #expect(v1.first == "count")   // to assign
    }

    @Test func anExpressionOffersVariablesAndFunctions() throws {
        let offered = try names("function cube2() = 1;\ncount = 1;\nx = c‸")
        #expect(offered.starts(with: ["count", "cube2"]))
        #expect(offered.contains("cos") && offered.contains("cross") && offered.contains("ceil"))
        #expect(!offered.contains("cube"))                                         // a module isn't an expression
    }

    @Test func matchingIgnoresCaseAndOrdersEachGroupAlphabetically() throws {
        let offered = try names("Width = 1; wall = 2;\nx = W‸")
        #expect(offered == ["wall", "Width"])
    }

    @Test func aDollarWordOffersDollarVariablesOnly() throws {
        let offered = try names("$mine = 1;\nx = $‸")
        #expect(offered.first == "$mine")
        #expect(Set(offered.dropFirst()) == BuiltinNames.specialVariables)
        let v2 = try names("x = $f‸")
        #expect(v2.sorted() == ["$fa", "$fn", "$fs"])
    }

    @Test func onlyNamesVisibleThereAreOffered() throws {
        let offered = try names("module m(inner) {}\nx = in‸")
        #expect(!offered.contains("inner"))
        let v3 = try names("module m(inner) {\n  x = in‸;\n}")
        #expect(v3.first == "inner")
    }

    @Test func yourNameHidesTheBuiltinOfTheSameName() throws {
        let cube = try items("module cube() {}\ncub‸").filter { $0.name == "cube" }
        #expect(cube.count == 1)
        #expect(cube.first?.isBuiltin == false)
        #expect(cube.first?.origin == "line 1")
    }

    @Test func nothingIsOfferedWhereNothingCompletes() throws {
        let v4 = try names("// cu‸")
        #expect(v4.isEmpty)
        let v5 = try names("module cu‸")
        #expect(v5.isEmpty)
    }

    @Test func anEmptyWordOffersEverythingForThePlace() throws {
        let offered = try names("x = ‸")
        #expect(offered.contains("PI") && offered.contains("sin") && offered.contains("x"))
    }

    @Test func aStaleAnalysisIsUsedOnlyWhileTheTextBeforeTheWordIsUnchanged() throws {
        // Typed after the analysis: the text before the word is the same.
        let v6 = try names("count = 1;\nx = co‸", analysed: "count = 1;\nx = ")
        #expect(v6.first == "count")
        // An edit before the word moves every offset: only built-ins until the next analysis.
        let moved = try items("cone = 1;\nx = co‸", analysed: "count = 1;\nx = ")
        #expect(!moved.contains { !$0.isBuiltin })
        #expect(moved.map(\.name) == ["concat", "cos"])
    }

    @Test func aDefinitionElsewhereIsShownByFileAndLine() throws {
        let files = MemoryLoader(files: [
            "/m/a.scad": "use <lib.scad>\nmodule own() {}\npart();",
            "/m/lib.scad": "\nmodule part() {}",
        ])
        let resolution = files.resolve("/m/a.scad")
        let part = try #require(resolution.bindings.first { $0.name == "part" })
        let own = try #require(resolution.bindings.first { $0.name == "own" })
        #expect(CompletionCandidates.origin(of: part.location, in: resolution) == "lib.scad:2")
        #expect(CompletionCandidates.origin(of: own.location, in: resolution) == "line 2")
    }
}
