import Foundation
import Testing
@testable import SCADEditor

/// The app, `Tools/scad-batch` and OpenSCAD 2026.10.31 itself take the same
/// set files and refuse the same ones: a file OpenSCAD can't read renders as
/// the defaults without failing, so the app and the script must refuse it
/// first, and must not refuse one OpenSCAD reads.
@Suite("Parameter-set files — the app, the script and OpenSCAD agree")
struct ParameterSetFileParityTests {

    struct Probe: CustomTestStringConvertible, Sendable {
        let label: String
        let bytes: [UInt8]
        var testDescription: String { label }

        init(_ label: String, _ text: String) {
            self.label = label
            bytes = Array(text.utf8)
        }

        init(_ label: String, bytes: [UInt8]) {
            self.label = label
            self.bytes = bytes
        }
    }

    static let probes: [Probe] = [
        Probe("a saved file", ParameterSetFileTests.saved),
        Probe("a byte-order mark", "\u{FEFF}{\"parameterSets\": {\"a\": {\"size\": \"5\"}}}"),
        Probe("a number beyond a double", #"{"parameterSets": {"a": {"size": 1e999}}}"#),
        Probe("a surrogate pair", #"{"parameterSets": {"a😀": {"size": "5"}}}"#),
        Probe("NaN", #"{"parameterSets": {"a": {"size": NaN}}}"#),
        Probe("Infinity", #"{"parameterSets": {"a": {"size": Infinity}}}"#),
        Probe("trailing data", #"{"parameterSets": {"a": {"size": "5"}}} x"#),
        Probe("a second document", #"{"parameterSets": {"a": {"size": "5"}}} {}"#),
        Probe("a trailing comma", #"{"parameterSets": {"a": {"size": "5"},}}"#),
        Probe("a comment", #"{"parameterSets": {"a": {"size": "5"}}} // note"#),
        Probe("a raw tab in a name", "{\"parameterSets\": {\"a\tb\": {}, \"a\": {\"size\": \"5\"}}}"),
        Probe("an unpaired surrogate", #"{"parameterSets": {"a": {"size": "5"}, "b\ud800": {}}}"#),
        Probe("invalid UTF-8", bytes: Array(#"{"parameterSets": {"a": {"size": "5"}, "b"#.utf8) + [0xFF] + Array(#"": {}}}"#.utf8)),
    ]

    /// Whether OpenSCAD read `file`, rendering its set `a`: it echoes the
    /// model's value either way, and says it can't open a parameter set
    /// when it can't read the file. The echo is required, so a run that
    /// printed nothing can't pass as a file OpenSCAD read. `nil` when it didn't run at all.
    private func openSCADReads(_ file: String, in batch: BatchScript) async throws -> (reads: Bool?, said: String) {
        let model = try batch.write("size = 2;\necho(size = size);\n", to: "model.scad")
        let echo = batch.folder.appending(path: "out.echo")
        let result = try await ProcessRunner.run(
            executable: GoldenAnswers.openSCADApp.appending(path: "Contents/MacOS/OpenSCAD"),
            arguments: [model, "-p", file, "-P", "a", "-o", echo.path(percentEncoded: false)])
        let echoed = (try? String(contentsOf: echo, encoding: .utf8)) ?? ""
        let said = "exit \(result.exitCode.map(String.init) ?? "none"): \(result.output) echo: \(echoed)"
        guard result.exitCode == 0, echoed.contains("ECHO: size = ") else { return (nil, said) }
        // With `-o *.echo` OpenSCAD writes this error into the echo file.
        return (!(result.output + echoed).contains("Cannot open Parameter Set"), said)
    }

    @Test(.enabled(if: GoldenAnswers.openSCADIsPinned, "OpenSCAD \(OpenSCADVersion.required) isn't installed in /Applications"),
          arguments: probes)
    func allThreeReadTheSameFiles(_ probe: Probe) async throws {
        let batch = try BatchScript()
        let file = batch.folder.appending(path: "sets.json")
        try Data(probe.bytes).write(to: file)
        let path = file.path(percentEncoded: false)
        let model = try batch.write("cube(1);\n", to: "cube.scad")

        let (reads, output) = try await openSCADReads(path, in: batch)
        let openSCAD = try #require(reads, "OpenSCAD didn't run: \(output)")
        let script = try await batch.run(["--list", model, path])
        let app: ParameterSetFileError?
        do {
            _ = try ParameterSetFile(data: Data(probe.bytes))
            app = nil
        } catch {
            app = error
        }
        if openSCAD {
            #expect(app == nil, "the app refused what OpenSCAD reads: \(app?.message ?? ""); OpenSCAD: \(output)")
            // The script may still refuse its names; never the file.
            #expect(!script.output.contains("the set file isn't"), "the script refused what OpenSCAD reads: \(script.output)")
        } else {
            guard case .notJSON = app else {
                Issue.record("the app read what OpenSCAD can't")
                return
            }
            #expect(script.exitCode == BatchScript.refused && script.output.contains("isn't JSON as OpenSCAD reads it"),
                    "the script: \(script.output)")
        }
    }
}
