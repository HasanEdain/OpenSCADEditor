import Foundation
import Testing
@testable import SCADEditor

/// Go to definition and the refactorings' hides-a-built-in check read a
/// gated built-in (`ExperimentalBuiltins`) as coloring and completion do:
/// a built-in while the document's features enable it, an ordinary name
/// otherwise.
@Suite("Gated built-ins — looked up and protected while enabled")
struct GatedBuiltinsLookupTests {

    private static let objects: Set<String> = ["object-function"]

    private func resolution(_ text: String, features: Set<String>) -> ScopeResolution {
        ScopeResolution(Parser.parse(SourceText(text)), features: features)
    }

    /// Where go to definition leads from the start of `name` in `text`.
    private func target(_ text: String, at name: String, features: Set<String>) throws -> DefinitionTarget? {
        let found = try #require(text.range(of: name))
        let offset = SourceOffset(utf8: text.utf8.distance(from: text.startIndex, to: found.lowerBound))
        return DefinitionLookup.target(at: offset, in: resolution(text, features: features))
    }

    @Test func goToDefinitionNamesAnEnabledOneABuiltin() throws {
        let text = "x = object(a = 1);\nroof() square(1);\n"
        #expect(try target(text, at: "object", features: Self.objects) == .builtin(name: "object", namespace: .function))
        #expect(try target(text, at: "object", features: []) == .undefined(name: "object"))
        #expect(try target(text, at: "roof", features: ["roof"]) == .builtin(name: "roof", namespace: .module))
        #expect(try target(text, at: "roof", features: []) == .undefined(name: "roof"))
    }

    @Test func renamingToAnEnabledOneIsRefused() throws {
        let text = "function f() = 1;\nmodule m() {}\n"
        func refusal(_ name: String, to newName: String, features: Set<String>) throws -> RenameRefusal? {
            let found = resolution(text, features: features)
            let binding = try #require(found.bindings.first { $0.name == name })
            return RenamePlan.refusal(of: newName, for: binding, in: found)
        }
        #expect(try refusal("f", to: "has_key", features: Self.objects) == .hidesBuiltin("has_key"))
        #expect(try refusal("f", to: "has_key", features: []) == nil)
        #expect(try refusal("m", to: "roof", features: ["roof"]) == .hidesBuiltin("roof"))
        #expect(try refusal("m", to: "roof", features: []) == nil)
        // A module isn't hidden by a function's name, nor the other way.
        #expect(try refusal("m", to: "object", features: Self.objects) == nil)
    }

    @Test func extractingToAnEnabledOneIsRefused() throws {
        let text = "cube(1);\n"
        let source = SourceText(text)
        let range = try #require(SourceRange(start: SourceOffset(utf8: 0), end: SourceOffset(utf8: "cube(1);".utf8.count)))
        func plan(named name: String, features: Set<String>) -> Result<ExtractPlan, ExtractRefusal> {
            ExtractPlan.make(selecting: range, named: name, in: resolution(text, features: features), source: source)
        }
        #expect(throws: ExtractRefusal.hidesBuiltin("roof")) { try plan(named: "roof", features: ["roof"]).get() }
        #expect(throws: Never.self) { try plan(named: "roof", features: []).get() }
    }
}
