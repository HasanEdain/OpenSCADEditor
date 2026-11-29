import Foundation
import Testing
@testable import SCADEditor

/// The names visible at a place (`VisibleScopes.names(at:)`): a use written
/// there resolves to the definition the place says, by OpenSCAD's rules.
@Suite("Visible names — what a use written here would mean", .timeLimit(.minutes(1)))
struct VisibleNamesTests {

    /// The line of each name visible at the start of the `occurrence`-th
    /// `marker` in `text`, by namespace and name.
    private func visible(in text: String, at marker: String, occurrence: Int = 0,
                         loader: MemoryLoader? = nil, path: String = "/m/a.scad") throws -> [String: Int] {
        let resolution = loader?.resolve(path) ?? ScopeResolution(Parser.parse(SourceText(text)))
        let source = try #require(resolution.trees[resolution.file]?.source)
        var from = source.text.startIndex
        for _ in 0 ..< occurrence {
            let found = try #require(source.text.range(of: marker, range: from ..< source.text.endIndex))
            from = found.upperBound
        }
        let found = try #require(source.text.range(of: marker, range: from ..< source.text.endIndex))
        let offset = SourceOffset(utf8: source.text.utf8.distance(from: source.text.startIndex, to: found.lowerBound))
        var lines: [String: Int] = [:]
        for name in resolution.visibility.names(at: offset) {
            let bound = resolution.trees[name.binding.file]?.source.position(of: name.binding.range.start)
            lines["\(name.namespace) \(name.name)"] = bound?.line ?? -1
        }
        return lines
    }

    @Test func aModuleBodySeesItsParametersAndTheFile() throws {
        let names = try visible(in: "w = 1;\nmodule m(w, h) {\n  \n  cube(1);\n}\nfunction f() = 2;", at: "  \n")
        #expect(names["variable w"] == 2)                              // the parameter shadows the file's
        #expect(names["variable h"] == 2)
        #expect(names["module m"] == 2)
        #expect(names["function f"] == 6)                              // hoisted
    }

    @Test func outsideAModuleItsParametersAreNotVisible() throws {
        let names = try visible(in: "module m(h) {\n  cube(h);\n}\n\nm(1);", at: "m(1)")
        #expect(names["variable h"] == nil)
        #expect(names["module m"] == 1)
    }

    @Test func aLetVariableIsSeenAfterItsOwnArgument() throws {
        let text = "i = 1;\nx = let(i = i + 5, j = i) j;"
        #expect(try visible(in: text, at: "i + 5")["variable i"] == 1)  // its own value reads the outer i
        #expect(try visible(in: text, at: "i)")["variable i"] == 2)     // the next sees the let's
        #expect(try visible(in: text, at: "j;")["variable j"] == 2)
    }

    @Test func anAssignmentsValueSeesOnlyVariablesAssignedBefore() throws {
        let text = "a = 1;\nb = a;\nc = 3;"
        let names = try visible(in: text, at: "a;")
        #expect(names["variable a"] == 1)
        #expect(names["variable c"] == nil)
        #expect(try visible(in: text + "\n", at: "c = 3")["variable c"] == 3)   // a statement sees every one
    }

    @Test func aFunctionLiteralInALetSeesTheWholeLet() throws {
        let names = try visible(in: "x = let(f = function(n) n, g = 1) 0;", at: "n,")
        #expect(names["variable f"] == 1)
        #expect(names["variable g"] == 1)
        #expect(names["variable n"] == 1)
    }

    @Test func aDollarVariableIsNotSeenPastACall() throws {
        let text = "$w = 1;\nmodule m() {\n  cube(2);\n}\necho($w);"
        #expect(try visible(in: text, at: "cube")["variable $w"] == nil)    // its callers set it
        #expect(try visible(in: text, at: "$w)")["variable $w"] == 1)
    }

    @Test func loopVariablesAreSeenInTheLoopOnly() throws {
        let text = "for (i = [0:2], j = [0:i]) cube(i);\necho(1);\nv = [for (k = [0:2]) k];"
        #expect(try visible(in: text, at: "cube")["variable j"] == 1)
        #expect(try visible(in: text, at: "i])")["variable i"] == 1)
        #expect(try visible(in: text, at: "echo")["variable i"] == nil)
        #expect(try visible(in: text, at: "k]")["variable k"] == 3)
    }

    @Test func aUsedFilesModulesAndFunctionsAreVisibleItsVariablesNot() throws {
        let files = MemoryLoader(files: [
            "/m/a.scad": "use <lib.scad>\nmodule own() {}\n\ncube(1);",
            "/m/lib.scad": "x = 1;\nmodule part() {}\nfunction f() = 2;\nmodule own() {}",
        ])
        let names = try visible(in: "", at: "cube", loader: files)
        #expect(names["module part"] == 2)
        #expect(names["function f"] == 3)
        #expect(names["variable x"] == nil)
        #expect(names["module own"] == 2)                              // the file's own wins
    }

    @Test func anIncludedFilesNamesAreVisible() throws {
        let files = MemoryLoader(files: [
            "/m/a.scad": "include <c.scad>\ncube(1);",
            "/m/c.scad": "x = 1;\nmodule m() {}",
        ])
        let names = try visible(in: "", at: "cube", loader: files)
        #expect(names["variable x"] == 1)
        #expect(names["module m"] == 2)
    }

    @Test func anEmptyFileShowsNothingAndItsEndIsInTheFile() throws {
        #expect(ScopeResolution(Parser.parse(SourceText(""))).visibility.names(at: SourceOffset(utf8: 0)).isEmpty)
        let names = try visible(in: "x = 1;\n", at: "\n")
        #expect(names["variable x"] == 1)
    }

    /// Every use in every fixture: what is visible where it is written holds
    /// the definition it resolves to, and nothing when it resolves to none.
    @Test(arguments: Fixture.allPaths)
    func everyUseInTheFixturesAgrees(_ path: String) throws {
        let fixture = try Fixture(path)
        let resolution = ScopeResolution(fixture.tree, loader: Fixture.loader)
        let argumentNames = Set(Self.argumentNames(in: fixture.tree.root))
        for use in resolution.uses where use.location.file == resolution.file && !argumentNames.contains(use.range) {
            let visible = resolution.visibility.names(at: use.range.start)
                .first { $0.name == use.name && $0.namespace == use.namespace }
            switch use.resolution {
            case .binding(let binding):
                #expect(visible?.binding == binding, "\(path): \(use.name) at \(use.range.start.utf8)")
            case .dynamic, .unresolved:
                #expect(visible == nil, "\(path): \(use.name) at \(use.range.start.utf8) is \(use.resolution)")
            }
        }
    }

    /// A named argument's name resolves to the callee's parameter, which isn't visible where the call is.
    private static func argumentNames(in node: SyntaxNode) -> [SourceRange] {
        let own = node.kind == .argument ? ScopeResolver.argumentName(node).map { [$0.range] } ?? [] : []
        return own + node.nodes.flatMap { argumentNames(in: $0) }
    }
}
