import Foundation
import Testing
@testable import SCADEditor

/// The batch naming rule in Swift (`BatchNaming`): each branch, and its
/// collision key against the volume it stands for.
/// `BatchNamingParityTests` checks it against the script.
@Suite("Batch naming — the rule")
struct BatchNamingTests {

    private func names(_ sets: [String], _ formats: [BatchFormat] = [.stl]) throws -> [String] {
        try BatchNaming.files(for: sets, formats: formats).map(\.fileName)
    }

    private func refusal(_ sets: [String], _ formats: [BatchFormat] = [.stl]) -> BatchNamingRefusal? {
        do {
            _ = try BatchNaming.files(for: sets, formats: formats)
            return nil
        } catch {
            return error
        }
    }

    @Test func eachSetsFormatsComeInTurn() throws {
        let files = try BatchNaming.files(for: ["a", "b"], formats: [.stl, .threeMF])
        #expect(files == [
            BatchFile(setName: "a", format: .stl, fileName: "a.stl"),
            BatchFile(setName: "a", format: .threeMF, fileName: "a.3mf"),
            BatchFile(setName: "b", format: .stl, fileName: "b.stl"),
            BatchFile(setName: "b", format: .threeMF, fileName: "b.3mf"),
        ])
    }

    @Test func separatorsAndControlsBecomeDashes() throws {
        #expect(try names(["1/8in", "x:y", "a\nb", "c\u{7F}d", "e\u{200B}f"]) == ["1-8in.stl", "x-y.stl", "a-b.stl", "c-d.stl", "e-f.stl"])
        // Not controls: spaces, accents, a line separator.
        #expect(try names(["Grande café", "g\u{2028}h"]) == ["Grande café.stl", "g\u{2028}h.stl"])
    }

    @Test func formatsNameTheirExtensionAndExport() {
        #expect(BatchFormat.stl.fileExtension == "stl" && BatchFormat.stl.exportFormat == "binstl")
        #expect(BatchFormat.asciiSTL.fileExtension == "stl" && BatchFormat.asciiSTL.exportFormat == "asciistl")
        #expect(BatchFormat.threeMF.fileExtension == "3mf" && BatchFormat.threeMF.exportFormat == "3mf")
    }

    @Test func theChecksComeInTheScriptsOrder() {
        // A NUL before everything else, then no sets, no formats, the formats' extensions.
        #expect(refusal(["", "a\u{0}"], []) == .nulInName)
        #expect(refusal([], []) == .noSets)
        #expect(refusal(["a"], []) == .noFormats)
        #expect(refusal(["", ""], [.stl, .binarySTL]) == .formatsShareExtension(.stl, .binarySTL))
        // Then name by name: a repeat, empty, hidden, too long, a collision.
        #expect(refusal(["", ""]) == .emptyName)
        #expect(refusal(["a", "a", ""]) == .repeatedSet("a"))
        #expect(refusal(["small", "Small", ".x"]) == .collision(first: "small", second: "Small", file: "Small.stl"))
        #expect(refusal([".x", "small", "Small"]) == .hiddenFile(set: ".x"))
    }

    @Test func namesAreComparedByTheirBytes() {
        // Canonically equivalent, so equal as Swift strings, yet two sets:
        // not a repeat, but one file on the volume.
        let composed = "Café", decomposed = "Cafe\u{301}"
        #expect(composed == decomposed)
        #expect(refusal([composed, decomposed]) == .collision(first: composed, second: decomposed, file: "\(decomposed).stl"))
        // A dot with an accent on it is still a leading dot to the volume.
        #expect(refusal([".\u{301}x"]) == .hiddenFile(set: ".\u{301}x"))
    }

    @Test func fileNamesUpTo255BytesAreKept() {
        let edge = String(repeating: "é", count: 125) + "x"
        #expect(refusal([edge]) == nil)
        #expect(refusal([edge + "x"]) == .tooLong(set: edge + "x", bytes: 256))
        // Checked per format: `.3mf` and `.stl` are the same length, `.png` too.
        let long = String(repeating: "a", count: 252)
        #expect(refusal([long], [.stl]) == .tooLong(set: long, bytes: 256))
    }

    @Test func messagesAreTheScripts() {
        #expect(BatchNamingRefusal.collision(first: "a", second: "A", file: "A.stl").message
                == "the sets 'a' and 'A' would both write 'A.stl'")
        #expect(BatchNamingRefusal.tooLong(set: "x", bytes: 300).message == "the set 'x' makes a file name of 300 bytes; the most is 255")
        #expect(BatchNamingRefusal.formatsShareExtension(.stl, .asciiSTL).message == "formats stl and asciistl both write .stl files")
    }

    /// Name pairs, each written on the test's own volume to see whether the
    /// second finds the first's file.
    private static let volumePairs: [(String, String)] = [
        ("a", "A"), ("a", "b"), ("Café", "Cafe\u{301}"), ("\u{F900}", "\u{8C48}"), ("🧩", "\u{F9E9}"),
        ("D\u{323}\u{307}", "D\u{307}\u{323}"), ("ǅ", "ǆ"), ("ẞ", "ß"), ("ß", "ss"), ("Σ", "ς"),
        ("İ", "i\u{307}"), ("İ", "i"), ("\u{212A}", "k"), ("ﬁ", "fi"), ("Ａ", "ａ"), ("Ａ", "A"),
        ("\u{10400}", "\u{10428}"), ("µ", "μ"), ("²", "2"), ("\u{D55C}", "\u{1112}\u{1161}\u{11AB}"),
    ]

    @Test func theKeyMatchesTheVolume() throws {
        let folder = FileManager.default.temporaryDirectory
            .appending(path: "BatchNamingVolume/\(UUID().uuidString)", directoryHint: .isDirectory)
        defer { try? FileManager.default.removeItem(at: folder) }
        func sameFile(_ first: String, _ second: String) throws -> Bool {
            let pair = folder.appending(path: UUID().uuidString, directoryHint: .isDirectory)
            try FileManager.default.createDirectory(at: pair, withIntermediateDirectories: true)
            try Data().write(to: pair.appending(path: first))
            return FileManager.default.fileExists(atPath: pair.appending(path: second).path(percentEncoded: false))
        }
        try #require(try sameFile("a", "A"), "the test's volume is case-sensitive, so it can't stand for the default one")
        for (first, second) in Self.volumePairs {
            let keysMatch = BatchNaming.collisionKey(of: first) == BatchNaming.collisionKey(of: second)
            #expect(try sameFile(first, second) == keysMatch, "\(first) and \(second)")
        }
    }
}
