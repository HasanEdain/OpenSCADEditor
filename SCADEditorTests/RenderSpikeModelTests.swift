#if DEBUG
import Foundation
import Testing
@testable import SCADEditor

@Suite("RenderSpikeModel — the spike's pure helpers")
struct RenderSpikeModelTests {

    @Test func findsOnlyTopLevelScadFilesByName() throws {
        let folder = FileManager.default.temporaryDirectory.appending(path: "spike-\(UUID().uuidString)")
        try FileManager.default.createDirectory(at: folder.appending(path: "Library"), withIntermediateDirectories: true)
        defer { try? FileManager.default.removeItem(at: folder) }
        for name in ["Use.scad", "Include.scad", "notes.txt", "Library/Library.scad"] {
            try Data().write(to: folder.appending(path: name))
        }
        #expect(RenderSpikeModel.scadFiles(in: folder).map(\.lastPathComponent) == ["Include.scad", "Use.scad"])
    }

    @Test func anUnreadableFolderHasNoFiles() {
        #expect(RenderSpikeModel.scadFiles(in: URL(filePath: "/nonexistent")).isEmpty)
    }

    @Test func picksOutTheLinesThatSayWhatWentWrong() {
        let output = "Geometries in cache: 1\nWARNING: Can't open library 'x.scad'.\nERROR: Parser error\nTotal rendering time"
        #expect(RenderSpikeModel.problems(in: output) == ["WARNING: Can't open library 'x.scad'.", "ERROR: Parser error"])
        #expect(RenderSpikeModel.problems(in: "").isEmpty)
    }

    @Test func formatsSecondsToMilliseconds() {
        #expect(RenderSpikeModel.seconds(.milliseconds(1500)) == "1.500")
        #expect(RenderSpikeModel.seconds(.zero) == "0.000")
    }
}
#endif
