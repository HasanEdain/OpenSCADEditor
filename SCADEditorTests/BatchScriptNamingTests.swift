import Foundation
import Testing
@testable import SCADEditor

/// `scad-batch`'s file names and the batches it refuses, read through its
/// `--list` mode, which runs no OpenSCAD (`ENGINEERING_LOCAL.md`, batch naming).
@Suite("Batch script — names and refusals")
struct BatchScriptNamingTests {

    private static let empty = "{}"

    private func names(_ result: ProcessResult) -> [String] {
        result.output.split(separator: "\n", omittingEmptySubsequences: false).dropLast().map(String.init)
    }

    @Test func eachSetIsNamedAfterItselfInTheFilesOrder() async throws {
        let sets = [("small", Self.empty), ("1/8in", Self.empty), ("Grande café", Self.empty),
                    ("a\nb", Self.empty), ("x:y", Self.empty), ("tab\there", Self.empty)]
        let result = try await BatchScript().listed(sets)
        #expect(result.exitCode == 0, "\(result.output)")
        #expect(names(result) == ["small.stl", "1-8in.stl", "Grande café.stl", "a-b.stl", "x-y.stl", "tab-here.stl"])
    }

    @Test func eachFormatGivesEachSetAFile() async throws {
        let result = try await BatchScript().listed([("a", Self.empty), ("b", Self.empty)], formats: ["stl", "3mf"])
        #expect(result.exitCode == 0, "\(result.output)")
        #expect(names(result) == ["a.stl", "a.3mf", "b.stl", "b.3mf"])
        let ascii = try await BatchScript().listed([("a", Self.empty)], formats: ["asciistl", "off"])
        #expect(names(ascii) == ["a.stl", "a.off"])
    }

    @Test func aNameOfTheMostBytesIsKept() async throws {
        // 125 two-byte letters and `.stl`: 254 bytes.
        let name = String(repeating: "é", count: 125)
        let result = try await BatchScript().listed([(name, Self.empty)])
        #expect(result.exitCode == 0, "\(result.output)")
        #expect(names(result) == ["\(name).stl"])
    }

    @Test func listingNeedsNoOpenSCAD() async throws {
        let batch = try BatchScript()
        let model = try batch.write("cube(1);\n", to: "model.scad")
        let sets = try batch.writeSets([("a", Self.empty)])
        let result = try await batch.run(["--list", "--openscad", "/nonexistent/OpenSCAD", model, sets])
        #expect(result.exitCode == 0, "\(result.output)")
    }

    /// A batch the script refuses, and a part of the reason it gives.
    struct Refusal: CustomTestStringConvertible, Sendable {
        let label: String
        let sets: [String]
        var formats: [String] = []
        let reason: String
        var testDescription: String { label }
    }

    private static let decomposed = "Cafe\u{301}"

    static let refusals: [Refusal] = [
        Refusal(label: "an empty name", sets: [""], reason: "empty name"),
        Refusal(label: "a leading dot", sets: [".hidden"], reason: "hidden file"),
        Refusal(label: "names differing by case", sets: ["small", "Small"], reason: "would both write"),
        Refusal(label: "non-ASCII differing by case", sets: ["ÉCOLE", "école"], reason: "would both write"),
        Refusal(label: "composed and decomposed", sets: ["Café", decomposed], reason: "would both write"),
        Refusal(label: "names alike after replacement", sets: ["a/b", "a:b"], reason: "would both write"),
        Refusal(label: "a repeated name", sets: ["a", "b", "a"], reason: "repeats the set 'a'"),
        Refusal(label: "a repeat beside itself", sets: ["a", "a"], reason: "repeats the set 'a'"),
        Refusal(label: "a name over 255 bytes", sets: [String(repeating: "é", count: 126)], reason: "256 bytes"),
        Refusal(label: "two formats writing .stl", sets: ["a"], formats: ["stl", "binstl"], reason: "both write .stl"),
        Refusal(label: "an unknown format", sets: ["a"], formats: ["amf"], reason: "unknown format"),
        Refusal(label: "no sets", sets: [], reason: "no parameter sets"),
    ]

    @Test(arguments: refusals)
    func aBatchIsRefusedBeforeAnythingRuns(_ refusal: Refusal) async throws {
        let result = try await BatchScript().listed(refusal.sets.map { ($0, Self.empty) }, formats: refusal.formats)
        #expect(result.exitCode == BatchScript.refused)
        #expect(result.output.hasPrefix("scad-batch: ") && result.output.contains(refusal.reason), "\(result.output)")
    }

    @Test(arguments: ["not json", "{\"parameterSets\": []}", "{\"parameterSets\": {\"a\": 1}}", "{}"])
    func aFileThatIsntASetFileIsRefused(_ text: String) async throws {
        let batch = try BatchScript()
        let model = try batch.write("cube(1);\n", to: "model.scad")
        let sets = try batch.write(text, to: "sets.json")
        let result = try await batch.run(["--list", model, sets])
        #expect(result.exitCode == BatchScript.refused)
        #expect(result.output.contains("isn't a parameter-set file"), "\(result.output)")
    }

    @Test(arguments: [["--jobs", "0"], ["--jobs", "two"], ["--format"], ["--bogus"], ["only-one.scad"]])
    func aWrongCommandLineIsRefused(_ arguments: [String]) async throws {
        let result = try await BatchScript().run(arguments)
        #expect(result.exitCode == BatchScript.refused)
        #expect(result.output.hasPrefix("scad-batch: "), "\(result.output)")
    }
}
