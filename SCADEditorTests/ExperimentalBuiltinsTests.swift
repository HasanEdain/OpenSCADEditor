import Foundation
import Testing
@testable import SCADEditor

/// Built-ins gated by an experimental feature: with it off, OpenSCAD
/// 2026.10.31's two warnings on the call's line each time it runs; with it
/// on, a built-in like any other (`ExperimentalBuiltins`).
struct ExperimentalBuiltinsTests {

    private static let notEnabled = "Experimental builtin function 'import' is not enabled"
    private static let unknown = "Ignoring unknown function 'import'"

    /// The static warnings scope resolution gives `text`, as `line: message`.
    private static func staticWarnings(_ text: String, features: Set<String> = []) -> [String] {
        let tree = Parser.parse(SourceText(text))
        return ScopeResolution(tree, features: features).warnings().map { "\($0.line): \($0.message)" }
    }

    @Test func aDisabledFunctionGivesBothWarningsInOpenSCADsOrder() async {
        let text = "x = import(\"a.json\");\n"
        #expect(await Evaluate.diagnostics(text) == ["1: \(Self.notEnabled)", "1: \(Self.unknown)"])
        #expect(Self.staticWarnings(text) == ["1: \(Self.notEnabled)", "1: \(Self.unknown)"])
    }

    @Test func aDisabledFunctionWarnsEachTimeItRuns() async {
        let text = "for (i = [0:1]) echo(import(\"a.json\"));\n"
        let once = ["1: \(Self.notEnabled)", "1: \(Self.unknown)"]
        #expect(await Evaluate.diagnostics(text) == once + once)
    }

    @Test func anEnabledFunctionIsKnown() async {
        let text = "x = import(\"a.json\");\n"
        // Known, so called: an unsaved document reads no relative file.
        #expect(await Evaluate.diagnostics(text, features: ["import-function"]) == ["1: Could not read file 'a.json'"])
        #expect(Self.staticWarnings(text, features: ["import-function"]).isEmpty)
    }

    @Test func eachFunctionNeedsItsOwnFeature() async {
        let text = "x = object(a = 1);\ny = has_key(x, \"a\");\nz = import(\"a.json\");\n"
        let warnings = await Evaluate.diagnostics(text, features: ["import-function"])
        #expect(warnings == ["1: Experimental builtin function 'object' is not enabled",
                             "1: Ignoring unknown function 'object'",
                             "2: Experimental builtin function 'has_key' is not enabled",
                             "2: Ignoring unknown function 'has_key'",
                             "3: Could not read file 'a.json'"])
    }

    @Test func aFunctionOfTheSameNameIsTheUsers() async {
        let text = "function import(file) = 1;\nx = import(\"a.json\");\n"
        #expect(await Evaluate.diagnostics(text).isEmpty)
        #expect(Self.staticWarnings(text).isEmpty)
    }

    @Test func anUnknownFunctionGivesOnlyItsOwnWarning() async {
        #expect(await Evaluate.diagnostics("x = imports(1);\n") == ["1: Ignoring unknown function 'imports'"])
    }

    @Test(arguments: [
        ("len", Set<String>(), true, false),
        ("import", Set<String>(), false, true),
        ("import", Set(["import-function"]), true, false),
        ("import", Set(["object-function"]), false, true),
        ("has_key", Set(["object-function"]), true, false),
        ("imports", Set(["import-function"]), false, false),
        ("", Set<String>(), false, false),
    ])
    func gating(name: String, features: Set<String>, isFunction: Bool, isDisabled: Bool) {
        #expect(ExperimentalBuiltins.isFunction(name, enabling: features) == isFunction)
        #expect(ExperimentalBuiltins.isDisabledFunction(name, enabling: features) == isDisabled)
    }

    @Test func noFeatureIsFollowedWithoutPreferences() {
        #expect(OpenSCADFeatureStatus.notGranted.followed.isEmpty)
        #expect(OpenSCADFeatureStatus.unreadable(reason: "x").followed.isEmpty)
    }

    @Test(arguments: [
        ("import-function", false),
        ("object-function", false),
        ("predictible-output", false),
        ("ai-features", false),
        ("roof", false),
        ("vector-swizzle", false),
        ("lazy-union", false),
        ("a-feature-from-a-later-openscad", true),
    ])
    func settingsMarksOnlyFeaturesTheEditorMayGetWrong(_ feature: String, _ marked: Bool) {
        #expect(EditorFeatureSupport.isMarked(feature) == marked)
    }

    @Test func aFeatureIsNeverBothFollowedAndWithoutEffect() {
        #expect(EditorFeatureSupport.followed.isDisjoint(with: EditorFeatureSupport.noEffect))
    }

    @Test func onlyFeaturesTheEditorFollowsAreFollowed() {
        let status = OpenSCADFeatureStatus.read(OpenSCADFeatures(enabled: ["import-function", "object-function", "a-feature-from-a-later-openscad"]))
        #expect(status.followed.isSubset(of: EditorFeatureSupport.followed))
        #expect(status.followed == ["import-function", "object-function"])
    }
}
