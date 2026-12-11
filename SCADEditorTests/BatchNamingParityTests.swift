import Foundation
import Testing
@testable import SCADEditor

/// The app's batch naming and `Tools/scad-batch --list`, run on the same set
/// files and formats, give the same file names or the same refusal
/// (`ENGINEERING_LOCAL.md`, batch naming).
@Suite("Batch naming — the app and the script agree")
struct BatchNamingParityTests {

    struct Case: CustomTestStringConvertible, Sendable {
        let label: String
        let sets: [String]
        var formats: [BatchFormat] = [.stl]
        var testDescription: String { label }
    }

    private static let decomposedE = "e\u{301}"
    private static let threeByte = "€"
    private static let lineFeed: UInt8 = 0x0A

    static let cases: [Case] = [
        Case(label: "plain names", sets: ["small", "Large", "v1.2", "Grande café"]),
        Case(label: "separators", sets: ["1/8in", "x:y", "/", ":lead", "a//b"]),
        Case(label: "C0 controls", sets: ["a\nb", "c\td", "e\rf", "g\u{1}h", "i\u{1F}j"]),
        Case(label: "DEL and C1", sets: ["a\u{7F}b", "c\u{85}d", "e\u{9F}f"]),
        Case(label: "format characters", sets: ["a\u{200B}b", "c\u{FEFF}d", "e\u{200D}f", "g\u{2028}h", "i\u{2029}j"]),
        Case(label: "spaces and symbols", sets: [" lead", "trail ", "a*b?", "emoji 🧩", "\\back"]),
        Case(label: "case collision", sets: ["small", "Small"]),
        Case(label: "non-ASCII case collision", sets: ["ÉCOLE", "école"]),
        Case(label: "composed and decomposed", sets: ["Café", "Caf" + decomposedE]),
        Case(label: "Hangul composed and decomposed", sets: ["\u{D55C}", "\u{1112}\u{1161}\u{11AB}"]),
        Case(label: "CJK compatibility", sets: ["\u{F900}", "\u{8C48}"]),
        Case(label: "dotted capital I", sets: ["İ", "i\u{307}"]),
        Case(label: "dotted capital I and i", sets: ["İ", "i"]),
        Case(label: "titlecase digraph", sets: ["ǅ", "ǆ"]),
        Case(label: "sharp s", sets: ["ẞ", "ß"]),
        Case(label: "sharp s and ss", sets: ["ß", "ss"]),
        Case(label: "sigma forms", sets: ["Σ", "ς"]),
        Case(label: "Greek final sigma", sets: ["Σ", "σ"]),
        Case(label: "fi ligature", sets: ["ﬁ", "fi"]),
        Case(label: "Kelvin sign", sets: ["\u{212A}", "k"]),
        Case(label: "fullwidth and ASCII", sets: ["Ａ", "A"]),
        Case(label: "superscript and digit", sets: ["²", "2"]),
        Case(label: "Deseret case", sets: ["\u{10400}", "\u{10428}"]),
        Case(label: "emoji and a CJK compatibility character", sets: ["🧩", "\u{F9E9}"]),
        Case(label: "combining marks in either order", sets: ["D\u{323}\u{307}", "D\u{307}\u{323}"]),
        Case(label: "collision after replacement", sets: ["a/b", "a:b"]),
        Case(label: "repeated name", sets: ["a", "b", "a"]),
        Case(label: "repeat in a row", sets: ["a", "a"]),
        Case(label: "empty name", sets: ["a", ""]),
        Case(label: "leading dot", sets: [".hidden"]),
        Case(label: "dot alone", sets: ["."]),
        Case(label: "dot with a combining accent", sets: [".\u{301}x"]),
        Case(label: "dot after a separator", sets: ["/.x"]),
        Case(label: "255 bytes", sets: [String(repeating: "é", count: 125) + "x"]),
        Case(label: "256 bytes", sets: [String(repeating: "é", count: 126)]),
        Case(label: "three-byte characters at the edge", sets: [String(repeating: threeByte, count: 83) + "x"]),
        Case(label: "three-byte characters over", sets: [String(repeating: threeByte, count: 84)]),
        Case(label: "NUL in a name", sets: ["a", "b\u{0}c"]),
        Case(label: "no sets", sets: []),
        Case(label: "two formats", sets: ["a", "b"], formats: [.stl, .threeMF]),
        Case(label: "every extension", sets: ["a"], formats: [.asciiSTL, .threeMF, .off, .obj, .wrl, .pov, .svg, .dxf, .pdf, .png, .csg]),
        Case(label: "formats sharing .stl", sets: ["a"], formats: [.stl, .binarySTL]),
        Case(label: "ASCII and binary STL", sets: ["a"], formats: [.threeMF, .asciiSTL, .binarySTL]),
        Case(label: "a format twice", sets: ["a"], formats: [.off, .off]),
        Case(label: "too long in one format only", sets: [String(repeating: "a", count: 251)], formats: [.stl, .threeMF]),
    ]

    /// What the script's output says, read the same way as the Swift rule's
    /// answer: file names, or a refusal's message.
    private enum Answer: Equatable {
        case files([String])
        case refused(String)
    }

    private func script(_ testCase: Case) async throws -> Answer {
        let batch = try BatchScript()
        let model = try batch.write("cube(1);\n", to: "model.scad")
        let sets = try batch.writeSets(testCase.sets.map { ($0, "{}") })
        let result = try await batch.run(["--list"] + testCase.formats.flatMap { ["--format", $0.rawValue] } + [model, sets])
        switch result.exitCode {
        case 0:
            // Split on line feeds alone, by byte: no name holds one, and
            // Swift's own line breaking would also split at U+2028.
            let lines = Data(result.output.utf8).split(separator: Self.lineFeed, omittingEmptySubsequences: false).dropLast()
            return .files(lines.map { String(decoding: $0, as: UTF8.self) })
        case BatchScript.refused:
            return .refused(result.output)
        default:
            Issue.record("scad-batch exited \(result.exitCode.map(String.init) ?? "by timeout"): \(result.output)")
            return .refused(result.output)
        }
    }

    private func app(_ testCase: Case) -> Answer {
        do {
            return .files(try BatchNaming.files(for: testCase.sets, formats: testCase.formats).map(\.fileName))
        } catch {
            return .refused("scad-batch: \(error.message)\n")
        }
    }

    @Test(arguments: cases)
    func theAppAndTheScriptAgree(_ testCase: Case) async throws {
        let fromScript = try await script(testCase)
        let fromApp = app(testCase)
        // Byte for byte: `==` on strings would pass canonically equivalent names.
        switch (fromScript, fromApp) {
        case let (.files(script), .files(app)):
            #expect(script.map { Array($0.utf8) } == app.map { Array($0.utf8) }, "script \(script), app \(app)")
        default:
            #expect(fromScript == fromApp)
        }
    }
}
