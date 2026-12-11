import Foundation
import Testing
@testable import SCADEditor

/// `roof()` under the `roof` feature, against OpenSCAD 2026.10.31's
/// warnings (checked by running it).
struct RoofTests {

    private static let features: Set<String> = ["roof"]

    /// `text`'s echoes, and its warnings as `line: message`: the static
    /// ones, then evaluation's.
    private static func run(_ text: String, features: Set<String> = features)
        async -> (echoes: [String], warnings: [String]) {
        let tree = Parser.parse(SourceText(text))
        let evaluation = await Evaluation.run(tree, features: features)
        let resolution = ScopeResolution(tree, features: features)
        let warnings = (resolution.warnings() + evaluation.diagnostics).map { "\($0.line): \($0.message)" }
        return (evaluation.echoes.map(\.text), warnings)
    }

    @Test func withTheFeatureOffItGivesOpenSCADsTwoWarnings() async {
        let result = await Self.run("roof() square(1);\n", features: [])
        #expect(result.warnings == ["1: Experimental builtin module 'roof' is not enabled",
                                    "1: Ignoring unknown module 'roof'",
                                    "1: Experimental builtin module 'roof' is not enabled",
                                    "1: Ignoring unknown module 'roof'"])
    }

    @Test func withTheFeatureOffItsChildrenDontRun() async {
        #expect(await Self.run("roof() echo(\"in\");\n", features: []).echoes.isEmpty)
    }

    @Test func withTheFeatureOnItIsKnownAndRunsItsChildren() async {
        let result = await Self.run("roof() { echo(\"in\"); square(1); }\nroof($fn = 5) echo($fn);\n")
        #expect(result.warnings.isEmpty)
        #expect(result.echoes == ["\"in\"", "5"])
    }

    @Test(arguments: [
        "roof() square(1);",
        "roof(method = \"voronoi\") square(1);",
        "roof(method = \"straight\", convexity = \"x\") square(1);",
        "roof(\"straight\") square(1);",
        "roof(convexity = 3, \"straight\") square(1);",
        "roof(method = undef) square(1);",
    ])
    func aKnownOrMissingMethodSaysNothing(_ text: String) async {
        #expect(await Self.run(text + "\n").warnings.isEmpty)
    }

    @Test(arguments: [
        ("roof(method = \"Straight\") square(1);", "Straight"),
        ("roof(method = \"\") square(1);", ""),
        ("roof(method = \"a'b\") square(1);", "a'b"),
        ("roof(method = true) square(1);", "true"),
        ("roof(method = [1]) square(1);", "[1]"),
        ("roof(method = 1.5) square(1);", "1.5"),
        ("roof(5) square(1);", "5"),
        ("module r() roof(method = $m) square(1);\nr($m = \"x\");", "x"),
    ])
    func anUnknownMethodWarnsAndUsesVoronoi(_ text: String, _ shown: String) async {
        let warnings = await Self.run(text + "\n").warnings
        #expect(warnings.map { $0.drop { $0 != " " }.dropFirst() } == ["Unknown roof method '\(shown)'. Using 'voronoi'."])
    }

    @Test func aModuleOfTheSameNameIsTheUsers() async {
        let result = await Self.run("module roof() echo(\"mine\");\nroof();\n", features: [])
        #expect(result.warnings.isEmpty)
        #expect(result.echoes == ["\"mine\""])
    }
}
