import Foundation
import Testing
@testable import SCADEditor

/// A file's customizer parameters as OpenSCAD 2026.10.31 reads them: each
/// probe exported by the pinned OpenSCAD (`--export-format=param`) and
/// compared value by value with the editor's reading
/// (`Spikes/CustomizerReading.md`).
@Suite("Customizer — parameters read as OpenSCAD reads them", .timeLimit(.minutes(2)))
struct CustomizerReaderTests {

    /// Each probes one part of the reading; every case from the spike.
    static let probes: [(name: String, text: String)] = [
        ("unannotated", "a = 5;\nb = 2.5;\nc = true;\nd = \"text\";\ne = [1, 2, 3];\nf = 0x10;\ng = -4;\n$fn = 12;\ncube(1);\n"),
        ("not parameters", "a = 2 * 3;\nb = a;\nc = [1, \"a\"];\nd = undef;\ne = [[1]];\nf = 1;\ncube(1);\n"),
        ("steps and lengths", "a = 2.5; // 0.5\nb = \"lid\"; // 8\nc = [1.5, 2]; // 0.5\nd = 3; //0.25\ncube(1);\n"),
        ("sliders", "a = 30; // [100]\nb = 10; // [5:50]\nc = 4; // [0:2:20]\nd = 0; // [-45:0.5:45]\ne = 5; // [ 0 : 5 ]\nf = [1, 2]; // [0:10]\ncube(1);\n"),
        ("widened sliders", "a = 5; // [10:20]\nb = 2; // [0:0.25:1.5]\nc = 5; // [10:-1:0]\nd = -2; // [-5]\ncube(1);\n"),
        ("dropdowns", "a = 12; // [8, 12, 16]\nb = \"matte\"; // [matte, gloss]\nc = 2; // [1:Small, 2:Medium, 3:Large]\nd = \"PLA\"; // [PLA:Plastic, PETG:Tough plastic]\ne = 2; // [1, 2, \"three\"]\nf = \"box\"; // [box, round, \"rounded box\"]\ncube(1);\n"),
        ("dropdowns lacking their value", "a = 7; // [1, 2, 3]\nb = \"x\"; // [a:Apple, b:Banana]\ncube(1);\n"),
        ("not annotations", "a = 3; // [1,2,3] trailing words\nb = 4; // comment [1:5]\nc = true; // [0:1]\nd = [1, 2]; // [1, 2]\ncube(1);\n"),
        ("captions", "// Caption one\na = 1;\n// first\n// second\nb = 2;\n// gap\n\nc = 3;\n/* block */\nd = 4;\ne = 5;\ncube(1);\n"),
        ("groups", "/* [ Spaced Group ] */\na = 1;\n/* note */\nb = 2;\n/* [G] */\nc = 3;\nd = 4; /* [0:5] */\ne = 5;\n/* [Hidden] */\nf = 6;\n/* note2 */\ng = 7;\n/* [After] */\nh = 8;\ncube(1);\n"),
        ("the first brace", "a = 1;\nmodule m() cube(1);\nfunction f() = 1;\nv = [for (i = [0:1]) i];\n// {\nb = 2;\ns = \"{\";\nc = 3;\ncube(1);\n"),
        ("a block ends them", "a = 1;\nif (true) { cube(1); }\nb = 2;\n"),
        ("nothing", "cube(1);\n"),
        ("assigned twice", "// cap1\nx = 1; // [0:10]\ny = 5;\n/* [G] */\n// cap2\nx = 2; // [0:100]\nz = 1;\nz = 3;\n"),
        ("a syntax error", "a = 1;\nb = ;\n"),
    ]

    @Test(.enabled(if: GoldenAnswers.openSCADIsPinned, "OpenSCAD \(OpenSCADVersion.required) isn't installed in /Applications"),
          arguments: probes.map(\.name))
    func eachProbeReadsAsOpenSCADReadsIt(_ name: String) async throws {
        let text = try #require(Self.probes.first { $0.name == name }?.text)
        let exported = try await Self.export(text)
        let ours = CustomizerReader.parameters(in: Parser.parse(SourceText(text))).map(ExportedParameter.init)
        #expect(ours == exported, "\(name):\n ours \(ours)\n OpenSCAD's \(exported)")
    }

    /// Every fixture, read as OpenSCAD reads it.
    @Test(.enabled(if: GoldenAnswers.openSCADIsPinned, "OpenSCAD \(OpenSCADVersion.required) isn't installed in /Applications"),
          arguments: Fixture.allPaths)
    func eachFixtureReadsAsOpenSCADReadsIt(_ path: String) async throws {
        let text = try String(contentsOf: Fixture.folder.appending(path: path), encoding: .utf8)
        let exported = try await Self.export(text)
        let ours = CustomizerReader.parameters(in: Parser.parse(SourceText(text))).map(ExportedParameter.init)
        #expect(ours == exported, "\(path):\n ours \(ours)\n OpenSCAD's \(exported)")
    }

    /// OpenSCAD's export of `text`, written as a probe file, with the
    /// experimental features it names enabled (`FixtureFeatures`).
    static func export(_ text: String) async throws -> [ExportedParameter] {
        let folder = FileManager.default.temporaryDirectory.appending(path: "Customizer-\(UUID().uuidString)")
        try FileManager.default.createDirectory(at: folder, withIntermediateDirectories: true)
        defer { try? FileManager.default.removeItem(at: folder) }
        let file = folder.appending(path: "probe.scad"), output = folder.appending(path: "probe.json")
        try text.write(to: file, atomically: true, encoding: .utf8)
        _ = try await ProcessRunner.run(executable: GoldenAnswers.openSCADApp.appending(path: "Contents/MacOS/OpenSCAD"),
                                        arguments: FixtureFeatures.flags(for: text)
                                            + ["--export-format=param", "-o", output.path(percentEncoded: false),
                                               file.path(percentEncoded: false)])
        // A file OpenSCAD can't parse exports nothing: no parameters.
        guard FileManager.default.fileExists(atPath: output.path(percentEncoded: false)) else { return [] }
        return try ExportedParameter.parse(Data(contentsOf: output))
    }

    // MARK: Without OpenSCAD

    private func read(_ text: String) -> [CustomizerParameter] {
        CustomizerReader.parameters(in: Parser.parse(SourceText(text)))
    }

    @Test func aParameterKnowsWhereItsValueIsWritten() throws {
        let text = "width = 10; // [0:5:50]\n"
        let parameter = try #require(read(text).first)
        #expect(SourceText(text).string(in: parameter.valueRange) == "10")
        #expect(parameter.control == .slider(.init(min: 0, step: 5, max: 50)))
    }

    @Test func eachValueGetsItsControl() {
        let controls = read("a = 1;\nb = true;\nc = \"s\";\nd = [1, 2];\n").map(\.control)
        #expect(controls == [.spinbox(step: 1), .checkbox, .text(maxLength: nil), .vector(nil)])
    }

    @Test func aDropdownShowsItsLabelsAndPutsAMissingValueFirst() {
        let options = read("a = 7; // [1:One, 2]\n").first?.control
        #expect(options == .dropdown([.init(name: "7", value: .number(7)), .init(name: "One", value: .number(1)),
                                      .init(name: "2", value: .number(2))]))
    }

    @Test func nothingAfterTheFirstBraceAndNothingHiddenIsAParameter() {
        #expect(read("a = 1;\nmodule m() { }\nb = 2;\n").map(\.name) == ["a"])
        #expect(read("/* [Hidden] */\na = 1;\n").isEmpty)
        #expect(read("").isEmpty)
    }

    @Test func aNonASCIICaptionAndStringAreRead() throws {
        let parameter = try #require(read("// Breite in mm\nbreite = \"größer\";\n").first)
        #expect(parameter.caption == "Breite in mm")
        #expect(parameter.initial == .string("größer"))
    }
}
