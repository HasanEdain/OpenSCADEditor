import Foundation
import MeshViewKit
import Testing
@testable import SCADEditor

/// `scad-batch` rendering real sets through the pinned OpenSCAD: each set to
/// its own file, binary STL by default, a failed set reported while the rest
/// render.
@Suite("Batch script — rendering")
struct BatchScriptRenderTests {

    private static let fixture = Fixture.folder.appending(path: "Language/Customizer/CustomizerDropdown.scad")
    /// The fixture's model: `cube(size * 5)`.
    private static let sizeScale = 5.0
    /// A binary STL: an 80-byte header, a 4-byte count, 50 bytes a triangle.
    private static let stlHeaderBytes = 80, stlCountBytes = 4, stlTriangleBytes = 50
    private static let zipSignature = Data("PK".utf8)

    /// Whether `data` is a binary STL, by its size against its triangle count.
    private static func isBinarySTL(_ data: Data) -> Bool {
        guard data.count >= stlHeaderBytes + stlCountBytes else { return false }
        let count = data.dropFirst(stlHeaderBytes).prefix(stlCountBytes).reversed()
            .reduce(0) { $0 << 8 | Int($1) }
        return data.count == stlHeaderBytes + stlCountBytes + count * stlTriangleBytes
    }

    @Test(.enabled(if: GoldenAnswers.openSCADIsPinned, "OpenSCAD \(OpenSCADVersion.required) isn't installed in /Applications"))
    func eachSetRendersToItsOwnFile() async throws {
        let batch = try BatchScript()
        let sets = try batch.writeSets([("small", "{\"size\": \"1\"}"), ("Grande/large", "{\"size\": 3}")])
        let out = batch.folder.appending(path: "out")
        let result = try await batch.run(["--format", "stl", "--format", "3mf",
                                          Self.fixture.path(percentEncoded: false), sets, out.path(percentEncoded: false)])
        #expect(result.exitCode == 0, "\(result.output)")
        for (stem, size) in [("small", 1.0), ("Grande-large", 3.0)] {
            let stl = try Data(contentsOf: out.appending(path: "\(stem).stl"))
            #expect(Self.isBinarySTL(stl), "\(stem).stl")
            #expect(try STLReaderV1.mesh(from: stl).boundingBox.max.x == size * Self.sizeScale, "\(stem).stl")
            let threeMF = try Data(contentsOf: out.appending(path: "\(stem).3mf"))
            #expect(threeMF.prefix(Self.zipSignature.count) == Self.zipSignature, "\(stem).3mf")
        }
        // Nothing else is left behind, the hidden working folder included.
        let left = try FileManager.default.contentsOfDirectory(atPath: out.path(percentEncoded: false)).sorted()
        #expect(left == ["Grande-large.3mf", "Grande-large.stl", "small.3mf", "small.stl"])
    }

    @Test(.enabled(if: GoldenAnswers.openSCADIsPinned, "OpenSCAD \(OpenSCADVersion.required) isn't installed in /Applications"))
    func aFailedSetIsReportedAndTheRestRender() async throws {
        let batch = try BatchScript()
        let model = try batch.write("size = 2;\nassert(size < 3, \"too big\");\ncube(size);\n", to: "model.scad")
        let sets = try batch.writeSets([("big", "{\"size\": 4}"), ("small", "{\"size\": 1}")])
        let out = batch.folder.appending(path: "out")
        let result = try await batch.run(["--jobs", "1", model, sets, out.path(percentEncoded: false)])
        #expect(result.exitCode == BatchScript.failed)
        #expect(result.output.contains("FAILED  big.stl\n        ERROR: Assertion '(size < 3)' failed"), "\(result.output)")
        #expect(result.output.contains("wrote   small.stl"), "\(result.output)")
        let left = try FileManager.default.contentsOfDirectory(atPath: out.path(percentEncoded: false))
        #expect(left == ["small.stl"])
    }

    @Test func anotherOpenSCADIsRefused() async throws {
        let batch = try BatchScript()
        let model = try batch.write("cube(1);\n", to: "model.scad")
        let sets = try batch.writeSets([("a", "{}")])
        let out = batch.folder.appending(path: "out").path(percentEncoded: false)
        let other = try await batch.run(["--openscad", "/usr/bin/true", model, sets, out])
        #expect(other.exitCode == BatchScript.refused)
        #expect(other.output.contains("needs OpenSCAD \(OpenSCADVersion.required)"), "\(other.output)")
        let missing = try await batch.run(["--openscad", "/nonexistent/OpenSCAD", model, sets, out])
        #expect(missing.exitCode == BatchScript.refused)
        #expect(missing.output.contains("OpenSCAD isn't at"), "\(missing.output)")
        // Refused before anything runs: no output folder is made.
        #expect(!FileManager.default.fileExists(atPath: out))
    }
}
