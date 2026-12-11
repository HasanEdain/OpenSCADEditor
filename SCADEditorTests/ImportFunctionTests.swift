import Foundation
import Testing
@testable import SCADEditor

/// `import()` as a function under `import-function`, with files in memory
/// (`MemoryLoader`), against OpenSCAD 2026.10.31's answers (checked by
/// running it).
struct ImportFunctionTests {

    private static let features: Set<String> = ["import-function"]
    private static let document = "/m/doc.scad"

    /// What `text`, saved as `/m/doc.scad` beside `files`, echoes, and its
    /// warnings, as `line: message`.
    private static func run(_ text: String, _ files: [String: String] = [:], locked: Set<String> = [],
                            features: Set<String> = features) async -> (echoes: [String], warnings: [String]) {
        let loader = MemoryLoader(files: files.merging([document: text]) { first, _ in first }, locked: locked)
        let tree = Parser.parse(SourceText(text, file: SourceFileID(URL(filePath: document))))
        let evaluation = await Evaluation.run(tree, loader: loader, features: features)
        return (evaluation.echoes.map(\.text), evaluation.diagnostics.map { "\($0.line): \($0.message)" })
    }

    @Test func aJSONFileBesideTheDocumentIsItsValue() async {
        let result = await Self.run("echo(import(\"a.json\"), import(file = \"a.json\"));\n",
                                    ["/m/a.json": #"{"b": true, "n": 1, "z": null}"#])
        #expect(result.echoes == ["{ b = true; n = 1; z = undef; }, { b = true; n = 1; z = undef; }"])
        #expect(result.warnings.isEmpty)
    }

    @Test func aUsedFilesImportReadsBesideThatFile() async {
        let result = await Self.run("use <lib/l.scad>\necho(read());\n",
                                    ["/m/lib/l.scad": "function read() = import(\"s.json\");\n",
                                     "/m/lib/s.json": "{\"x\": 2}", "/m/s.json": "{\"x\": 1}"])
        #expect(result.echoes == ["{ x = 2; }"])
    }

    @Test func anAbsolutePathIsReadAsWritten() async {
        #expect(await Self.run("echo(import(\"/data/t.json\"));\n", ["/data/t.json": "true"]).echoes == ["true"])
    }

    @Test func extensionsMatchInAnyCaseAndTypeOverridesIt() async {
        let files = ["/m/up.JSON": "1", "/m/noext": "2"]
        #expect(await Self.run("echo(import(\"up.JSON\"), import(\"noext\", type = \"json\"), import(\"noext\", \"json\"));\n",
                               files).echoes == ["1, 2, 2"])
    }

    @Test(arguments: [
        ("import(\"missing.json\")", "Could not read file '/m/missing.json'"),
        ("import(\"bad.json\")", "Failed to parse file '/m/bad.json': unexpected 'b' at byte 1; expected a value"),
        ("import(\"m.stl\")", "Unsupported file extension '.stl' while trying to import 'm.stl'"),
        ("import()", "No file extension or type while trying to import ''"),
        ("import(5)", "No file extension or type while trying to import ''"),
        ("import(\"noext\")", "No file extension or type while trying to import 'noext'"),
        ("import(\"a.json\", type = \"JSON\")", "Unsupported file type 'JSON' while trying to import 'a.json'"),
        ("import(type = \"json\")", "Could not read file ''"),
        ("import(\"locked.json\")", "Could not read file '/m/locked.json'"),
    ])
    func aFailureIsUndefWithOpenSCADsWarning(_ call: String, _ warning: String) async {
        let result = await Self.run("echo(\(call));\n", ["/m/bad.json": "bad", "/m/a.json": "1", "/m/noext": "1",
                                                         "/m/locked.json": "1"], locked: ["/m/locked.json"])
        #expect(result.echoes == ["undef"])
        #expect(result.warnings == ["1: \(warning)"])
    }

    @Test func argumentsAreCheckedAsAFunctionsAre() async {
        let result = await Self.run("echo(import(\"a.json\", \"json\", 3));\necho(import(\"zz.json\", file = \"a.json\", foo = 1));\n",
                                    ["/m/a.json": "1"])
        #expect(result.echoes == ["1", "1"])
        #expect(result.warnings == ["1: Too many unnamed arguments supplied",
                                    "2: argument \"file\" overrides positional argument",
                                    "2: variable \"foo\" not specified as parameter"])
    }

    @Test func anUnsavedDocumentReadsNothingRelative() async {
        let tree = Parser.parse(SourceText("echo(import(\"a.json\"));\n"))
        let evaluation = await Evaluation.run(tree, loader: MemoryLoader(files: ["/a.json": "1"]), features: Self.features)
        #expect(evaluation.echoes.map(\.text) == ["undef"])
        #expect(evaluation.diagnostics.map(\.message) == ["Could not read file 'a.json'"])
    }

    @Test func withTheFeatureOffNothingIsRead() async {
        let result = await Self.run("echo(import(\"a.json\"));\n", ["/m/a.json": "1"], features: [])
        #expect(result.echoes == ["undef"])
        #expect(result.warnings.count == 2)
        let used = await Self.run("use <l.scad>\necho(read());\n",
                                  ["/m/l.scad": "function read() = import(\"a.json\");\n", "/m/a.json": "1"], features: [])
        #expect(used.echoes == ["undef"])
    }
}
