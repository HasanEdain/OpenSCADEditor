import Foundation
import Testing
@testable import SCADEditor

/// Where a use of a name leads (`DefinitionLookup`), as scope resolution
/// resolved it, and the note shown where it can't jump.
@Suite("Definition lookup — where a name leads")
struct DefinitionLookupTests {

    /// The target of the use at `‸`.
    private func target(_ marked: String, loader: MemoryLoader? = nil) throws -> DefinitionTarget? {
        let text = marked.replacingOccurrences(of: "‸", with: "")
        let offset = SourceOffset(utf8: marked[..<(try #require(marked.range(of: "‸"))).lowerBound].utf8.count)
        let resolution = loader?.resolve("/m/a.scad") ?? ScopeResolution(Parser.parse(SourceText(text)))
        return DefinitionLookup.target(at: offset, in: resolution)
    }

    private func here(_ text: String, _ name: String, occurrence: Int = 0) throws -> DefinitionTarget {
        let source = text as NSString
        var from = 0
        for _ in 0 ..< occurrence { from = NSMaxRange(source.range(of: name, range: NSRange(location: from, length: source.length - from))) }
        let at = source.range(of: name, range: NSRange(location: from, length: source.length - from)).location
        let range = try #require(SourceRange(start: SourceOffset(utf8: at), end: SourceOffset(utf8: at + name.utf8.count)))
        return .here(range)
    }

    @Test func aModuleCallLeadsToItsDefinition() throws {
        let text = "module box() {}\nbox();"
        #expect(try target("module box() {}\nb‸ox();") == here(text, "box"))
        #expect(try target("module box() {}\nbox‸();") == here(text, "box"))      // its end too
    }

    @Test func aVariableLeadsToTheAssignmentThatWins() throws {
        let text = "x = 1;\nx = 2;\necho(x);"
        #expect(try target("x = 1;\nx = 2;\necho(‸x);") == here(text, "x", occurrence: 1))
    }

    @Test func aNamedArgumentLeadsToItsParameter() throws {
        let text = "module box(w) {}\nbox(w = 3);"
        #expect(try target("module box(w) {}\nbox(‸w = 3);") == here(text, "w"))
    }

    @Test func builtInsAreNotedAsSuch() throws {
        #expect(try target("‸cube(1);") == .builtin(name: "cube", namespace: .module))
        #expect(try target("x = ‸sin(1);") == .builtin(name: "sin", namespace: .function))
        #expect(try target("x = ‸PI;") == .builtin(name: "PI", namespace: .variable))
        #expect(try target("x = ‸$fn;") == .builtin(name: "$fn", namespace: .variable))
    }

    @Test func aDollarVariableInAModuleIsSetByItsCaller() throws {
        #expect(try target("module m() { echo(‸$w); }") == .dynamic(name: "$w"))
    }

    @Test func anUnknownNameIsNotDefinedHere() throws {
        #expect(try target("‸nothing();") == .undefined(name: "nothing"))
    }

    @Test func aNameFromAUsedFileSaysWhere() throws {
        let files = MemoryLoader(files: [
            "/m/a.scad": "use <lib/gears.scad>\ngear();",
            "/m/lib/gears.scad": "\n\nmodule gear() {}",
        ])
        #expect(try target("use <lib/gears.scad>\n‸gear();", loader: files)
            == .elsewhere(name: "gear", kind: .module, file: "lib/gears.scad", line: 3))
    }

    @Test func nothingIsThereAwayFromAUse() throws {
        #expect(try target("module ‸box() {}") == nil)                        // a definition's own name
        #expect(try target("x = 1;‸ ") == nil)
    }

    @Test(arguments: [
        (DefinitionTarget.elsewhere(name: "gear", kind: .module, file: "gears.scad", line: 412), "gear: module in gears.scad, line 412"),
        (.elsewhere(name: "w", kind: .parameter, file: "b.scad", line: 2), "w: parameter in b.scad, line 2"),
        (.builtin(name: "cube", namespace: .module), "cube: built-in module"),
        (.dynamic(name: "$fn"), "$fn: set by whoever calls this module"),
        (.undefined(name: "size"), "size: not defined here"),
    ])
    func theNoteSaysWhereItComesFrom(_ target: DefinitionTarget, _ note: String) {
        #expect(target.note == note)
    }

    // MARK: Going back

    @Test func goingBackReturnsNewestFirstAndForgetsTheOldest() {
        var history = JumpHistory()
        for location in 0 ... JumpHistory.limit { history.push(NSRange(location: location, length: 0)) }
        #expect(history.places.count == JumpHistory.limit)
        #expect(history.pop()?.location == JumpHistory.limit)
        #expect(history.places.first?.location == 1)
        var empty = JumpHistory()
        #expect(empty.pop() == nil)
    }

    @Test func placesMoveWithEdits() {
        var history = JumpHistory()
        history.push(NSRange(location: 2, length: 1))
        history.push(NSRange(location: 20, length: 3))
        history.textEdited(in: NSRange(location: 10, length: 5), changeInLength: 5)       // inserted between
        #expect(history.places == [NSRange(location: 2, length: 1), NSRange(location: 25, length: 3)])
        history.textEdited(in: NSRange(location: 0, length: 0), changeInLength: -2)       // two deleted at the start
        #expect(history.places == [NSRange(location: 0, length: 1), NSRange(location: 23, length: 3)])
    }
}
