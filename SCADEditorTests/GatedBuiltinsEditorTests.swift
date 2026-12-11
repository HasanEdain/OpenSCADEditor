import Foundation
import Testing
@testable import SCADEditor

/// A gated built-in (`ExperimentalBuiltins`) in the editor: colored as a
/// built-in, offered in completion and Surround With, and completed with
/// its signature, while the document's features enable it; without them,
/// none of these, as OpenSCAD doesn't know it.
@Suite("Gated built-ins — colored and completed while enabled")
struct GatedBuiltinsEditorTests {

    private static let all: Set<String> = Set(ExperimentalBuiltins.modules.values).union(ExperimentalBuiltins.functions.values)

    /// The style each named token of `text` gets, by its text.
    private func styles(_ text: String, features: Set<String>) -> [String: HighlightStyle] {
        let live = LiveTokens(SourceText(text)).named(by: DocumentAnalysis(SourceText(text), features: features))
        return Dictionary(live.tokens.indices.compactMap { index in
            live.style(at: index).map { (live.source.string(in: live.tokens[index].range), $0) }
        }, uniquingKeysWith: { first, _ in first })
    }

    /// The names completion offers at `‸`.
    private func offered(_ marked: String, features: Set<String>) throws -> [String] {
        let text = marked.replacingOccurrences(of: "‸", with: "")
        let caret = marked[..<(try #require(marked.range(of: "‸"))).lowerBound].utf16.count
        let current = SourceText(text)
        let context = try #require(CompletionContext.at(caret, in: LiveTokens(current)))
        let analysis = DocumentAnalysis(current, features: features)
        return CompletionCandidates.items(for: context, analysis: analysis, current: current).map(\.name)
    }

    private static let calls = "x = object(a = 1);\ny = has_key(x, \"a\");\nz = import(\"a.json\");\nroof() square(1);\n"

    @Test func anEnabledGatedBuiltinIsColoredAsABuiltin() {
        let found = styles(Self.calls, features: Self.all)
        for name in ["object", "has_key", "import", "roof"] { #expect(found[name] == .builtin, "\(name)") }
    }

    @Test func aDisabledOneIsNot() {
        let found = styles(Self.calls, features: [])
        for name in ["object", "has_key", "import", "roof"] { #expect(found[name] == nil, "\(name)") }
        // Each needs its own feature: `import` as a function isn't `object-function`'s.
        let some = styles(Self.calls, features: ["object-function"])
        #expect(some["object"] == .builtin && some["has_key"] == .builtin && some["import"] == nil)
    }

    @Test func completionOffersAnEnabledOneOnly() throws {
        #expect(try offered("x = has‸", features: ["object-function"]) == ["has_key"])
        #expect(try offered("x = has‸", features: []).isEmpty)
        #expect(try offered("ro‸", features: ["roof"]).contains("roof"))
        #expect(try !offered("ro‸", features: []).contains("roof"))
        // `import` the module is stock; the function is gated.
        #expect(try offered("x = imp‸", features: ["import-function"]) == ["import"])
        #expect(try offered("x = imp‸", features: []).isEmpty)
    }

    @Test func itIsCompletedWithItsSignature() {
        func inserted(_ name: String, _ namespace: Namespace) -> String {
            let item = CompletionItem(name: name, namespace: namespace, isBuiltin: true, origin: nil, definition: nil)
            return CompletionInsertion.make(for: item, resolution: nil, callFollows: false).text
        }
        #expect(inserted("has_key", .function) == "has_key(object, key)")
        #expect(inserted("import", .function) == "import(file)")
        #expect(inserted("object", .function) == "object()")
        #expect(inserted("roof", .module) == "roof(method, convexity)")
    }

    @Test func surroundWithOffersAnEnabledModuleTakingChildren() {
        func names(_ features: Set<String>) -> [String] {
            let resolution = ScopeResolution(Parser.parse(SourceText("")), features: features)
            return SurroundCandidates.items(matching: "ro", at: SourceText("").end, in: resolution).map(\.name)
        }
        #expect(names(["roof"]).contains("roof"))
        #expect(!names([]).contains("roof"))
    }
}
