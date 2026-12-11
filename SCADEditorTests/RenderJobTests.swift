import Foundation
import MeshViewKit
import Synchronization
import Testing
@testable import SCADEditor

/// A render of the editor's current text: how OpenSCAD's answer is read,
/// and real renders through the pinned OpenSCAD, the text on its standard
/// input and its working folder the document's.
@Suite("Render — running OpenSCAD on the current text", .serialized, .timeLimit(.minutes(2)))
struct RenderJobTests {

    /// Stands in for OpenSCAD where the runner is replaced.
    private static let standIn = URL(filePath: "/tmp/OpenSCAD")
    /// In a folder that doesn't exist, so OpenSCAD starts from the fallback.
    private static let document = URL(filePath: "/Users/me/Box.scad")
    private static let noMesh = URL(filePath: "/tmp/Render-X/none.stl")

    private func outcome(_ output: String, exit: Int32? = 0, mesh: URL = noMesh) -> RenderOutcome {
        RenderJob.outcome(of: ProcessResult(exitCode: exit, output: output, duration: .milliseconds(500)),
                          mesh: mesh, documentName: "Box.scad")
    }

    // MARK: Reading the answer

    /// As 2026.10.31 names a model read from standard input.
    @Test func anErrorIsOpenSCADsOwnWithTheDocumentsName() {
        let failed = outcome("ERROR: Parser error: syntax error in file <stdin>, line 2\n", exit: 1)
        #expect(failed == .failed(reason: "ERROR: Parser error: syntax error in file Box.scad, line 2"))
    }

    /// 2026.10.31 exits with 1 for it.
    @Test func anEmptyModelThatExitsWithOneIsEmptyNotFailed() {
        #expect(outcome("Current top level object is empty.\n", exit: 1) == .empty(duration: .milliseconds(500)))
    }

    @Test func anUnreadLibraryFailsEvenWhenOpenSCADCarriesOn() {
        let line = "WARNING: Can't open library 'Library/Library.scad'. in file Box.scad, line 1"
        #expect(outcome("WARNING: Can't open library 'Library/Library.scad'. in file <stdin>, line 1\n", exit: 0)
                == .failed(reason: line))
    }

    @Test func aRunPastItsTimeFailsSayingSo() {
        #expect(outcome("", exit: nil).isFailure)
    }

    @Test func anEmptyModelIsSaid() {
        #expect(outcome("WARNING: Current top level object is empty.\n") == .empty(duration: .milliseconds(500)))
    }

    @Test func noMeshWrittenIsAFailure() {
        #expect(outcome("") == .failed(reason: "OpenSCAD wrote no mesh"))
    }

    /// As 2026.10.31 prints a failed assert: the empty line after the error doesn't hide it.
    @Test func anErrorWinsOverTheEmptyLineAfterIt() {
        let output = "ERROR: Assertion '(twice(2) == 4)' failed in file Box.scad, line 2\nCurrent top level object is empty.\n"
        #expect(outcome(output, exit: 1) == .failed(reason: "ERROR: Assertion '(twice(2) == 4)' failed in file Box.scad, line 2"))
    }

    /// OpenSCAD 2026.10.31 exits 0 and writes the model after Manifold repairs a mesh it couldn't take.
    @Test func aGeometryErrorWithNoPlaceDoesntFailARunThatSucceeded() {
        let output = "WARNING: PolySet -> Manifold conversion failed: NotManifold\nERROR: [manifold] Input mesh is not closed!\n"
        #expect(outcome(output, exit: 0) == .failed(reason: "OpenSCAD wrote no mesh"))   // got past the error: no mesh here
        #expect(outcome(output, exit: 1) == .failed(reason: "ERROR: [manifold] Input mesh is not closed!"))
    }

    /// Evaluation stopped at the error; OpenSCAD exits 0 with only the geometry before it.
    @Test func anErrorNamingItsPlaceFailsEvenWhenOpenSCADExitsZero() {
        let output = "ERROR: Assertion 'false' failed in file Box.scad, line 2\n"
        #expect(outcome(output, exit: 0) == .failed(reason: "ERROR: Assertion 'false' failed in file Box.scad, line 2"))
    }

    @Test func aFailureWithNoErrorLineGivesItsLastLine() {
        #expect(outcome("first\nlast\n", exit: 2) == .failed(reason: "last"))
        #expect(outcome("", exit: 2) == .failed(reason: "OpenSCAD exited with code 2"))
    }

    /// Called from the main actor, as the window calls it, the render (and
    /// with it the mesh's read) still runs off the main thread.
    @MainActor
    @Test func aRenderRunsOffTheMainThread() async {
        let onMain = Mutex<Bool?>(nil)
        _ = await RenderJob.run("cube(1);", document: nil, executable: Self.standIn) { _ in
            onMain.withLock { $0 = pthread_main_np() != 0 }
            throw CocoaError(.executableNotLoadable)
        }
        #expect(onMain.withLock { $0 } == false)
    }

    @Test func aLaunchThatThrowsFails() async {
        let result = await RenderJob.run("cube(1);", document: nil, executable: Self.standIn) { _ in
            throw CocoaError(.executableNotLoadable)
        }
        #expect(result == RenderResult(outcome: .failed(reason: "OpenSCAD didn't start")))
    }

    /// OpenSCAD said it succeeded, but what it wrote isn't an STL.
    @Test func aMeshThatCantBeReadFailsSayingWhy() throws {
        let folder = FileManager.default.temporaryDirectory.appending(path: "Render-\(UUID().uuidString)", directoryHint: .isDirectory)
        try FileManager.default.createDirectory(at: folder, withIntermediateDirectories: true)
        defer { try? FileManager.default.removeItem(at: folder) }
        let mesh = folder.appending(path: RenderJob.meshName)
        try Data("not a mesh".utf8).write(to: mesh)
        #expect(outcome("", mesh: mesh) == .failed(reason: STLReadErrorV1.notSTL.localizedDescription))
    }

    // MARK: Through the pinned OpenSCAD

    private static let executable = GoldenAnswers.openSCADApp.appending(path: "Contents/MacOS/OpenSCAD")

    private func render(_ text: String, document: URL? = nil) async -> RenderOutcome {
        await RenderJob.run(text, document: document, executable: Self.executable).outcome
    }

    /// A mesh Manifold repaired renders, its errors counted for the status line.
    @Test(.enabled(if: GoldenAnswers.openSCADIsPinned, "OpenSCAD \(OpenSCADVersion.required) isn't installed in /Applications"))
    func aRepairedMeshRendersWithItsErrorsCounted() async {
        let text = "polyhedron([[0,0,0],[1,0,0],[0,1,0]], [[0,1,2,5]]);\ncube(5);\n"
        let result = await RenderJob.run(text, document: nil, executable: Self.executable)
        guard case .rendered(let mesh, _, _) = result.outcome else {
            Issue.record("not rendered: \(result.outcome)")
            return
        }
        #expect(!mesh.triangles.isEmpty)
        #expect(result.messages.unlinedSummary?.contains("error") == true)
    }

    /// OpenSCAD exits 0 with the cube written, but the assert stopped it: still a failure.
    @Test(.enabled(if: GoldenAnswers.openSCADIsPinned, "OpenSCAD \(OpenSCADVersion.required) isn't installed in /Applications"))
    func anAssertAfterGeometryStillFails() async {
        #expect(await render("cube(1);\nassert(false);\n").isFailure)
    }

    /// The document's messages come back by line, a library's don't, and one with no line apart.
    @Test(.enabled(if: GoldenAnswers.openSCADIsPinned, "OpenSCAD \(OpenSCADVersion.required) isn't installed in /Applications"))
    func aRendersMessagesComeBackByLine() async {
        let text = "for (i = [0 : 1]) echo(u);\ntranslate(undef) cube(1);\ncube(5);\n"
        let result = await RenderJob.run(text, document: nil, executable: Self.executable)
        #expect(result.messages.lined == [
            .init(severity: .warning, text: "Ignoring unknown variable \"u\"", line: 1, count: 2),
            .init(severity: .warning, text: "Unable to convert translate(undef) parameter to a vec3 or vec2 of numbers", line: 2),
        ])
        #expect(result.messages.unlined.isEmpty)
    }

    @Test(.enabled(if: GoldenAnswers.openSCADIsPinned, "OpenSCAD \(OpenSCADVersion.required) isn't installed in /Applications"))
    func aModelRendersToAMesh() async {
        let result = await render("cube(10);\n")
        guard case .rendered(let mesh, _, _) = result else {
            Issue.record("not rendered: \(result)")
            return
        }
        #expect(mesh.triangleCount == 12)
        #expect(mesh.boundingBox == BoundingBoxV1(min: .zero, max: SIMD3(10, 10, 10)))
    }

    /// The text reads the library beside the document, from its folder; unsaved, it has none.
    @Test(.enabled(if: GoldenAnswers.openSCADIsPinned, "OpenSCAD \(OpenSCADVersion.required) isn't installed in /Applications"))
    func aFileThatUsesALibraryBesideItRenders() async throws {
        let document = Fixture.folder.appending(path: "Language/UseInclude/Use.scad")
        let text = try String(contentsOf: document, encoding: .utf8)
        guard case .rendered = await render(text, document: document) else {
            Issue.record("didn't render Use.scad's text")
            return
        }
        #expect(await render(text).isFailure)                            // unsaved, the library isn't found
    }

    @Test(.enabled(if: GoldenAnswers.openSCADIsPinned, "OpenSCAD \(OpenSCADVersion.required) isn't installed in /Applications"))
    func aFileThatImportsAMeshBesideItRenders() async throws {
        let document = Fixture.folder.appending(path: "NativePreview/UnsupportedImport.scad")
        let result = await render(try String(contentsOf: document, encoding: .utf8), document: document)
        guard case .rendered = result else {
            Issue.record("didn't render UnsupportedImport.scad's text: \(result)")
            return
        }
    }

    /// A path held in a variable, which no rewriting of literal paths could
    /// reach, resolves from the document's folder (Kitchen's `import(kitDocument)`).
    @Test(.enabled(if: GoldenAnswers.openSCADIsPinned, "OpenSCAD \(OpenSCADVersion.required) isn't installed in /Applications"))
    func aComputedPathResolvesFromTheDocumentsFolder() async {
        let document = Fixture.folder.appending(path: "NativePreview/UnsupportedImport.scad")
        let text = "shape = str(\"UnsupportedImport\", \"Shape.stl\");\nimport(shape);\n"
        let result = await render(text, document: document)
        guard case .rendered = result else {
            Issue.record("didn't render the computed import: \(result)")
            return
        }
        // Unsaved, there is no document folder to find it from.
        if case .rendered = await render(text) { Issue.record("an unsaved text found the mesh beside the document") }
    }

    /// A library found only along the editor's search path is found by
    /// OpenSCAD too: its own user library is below the sandbox's `HOME`.
    @Test(.enabled(if: GoldenAnswers.openSCADIsPinned, "OpenSCAD \(OpenSCADVersion.required) isn't installed in /Applications"))
    func aLibraryOnTheEditorsSearchPathIsFound() async throws {
        let library = FileManager.default.temporaryDirectory.appending(path: "Library-\(UUID().uuidString)", directoryHint: .isDirectory)
        try FileManager.default.createDirectory(at: library, withIntermediateDirectories: true)
        defer { try? FileManager.default.removeItem(at: library) }
        try Data("module block() cube(2);\n".utf8).write(to: library.appending(path: "Blocks Ü.scad"))
        let text = "use <Blocks Ü.scad>\nblock();\n"
        let found = await RenderJob.run(text, document: nil, executable: Self.executable,
                                        searchPath: LibrarySearchPath(folders: [library]))
        guard case .rendered = found.outcome else {
            Issue.record("the library on the search path wasn't found: \(found.outcome)")
            return
        }
        #expect(await render(text).isFailure)                            // without it, OpenSCAD can't find it
    }

    /// A document whose folder OpenSCAD can't start in still renders, from
    /// the temporary folder, its messages still naming it.
    @Test(.enabled(if: GoldenAnswers.openSCADIsPinned, "OpenSCAD \(OpenSCADVersion.required) isn't installed in /Applications"))
    func aFolderOpenSCADCantStartInFallsBack() async {
        let result = await RenderJob.run("cube(1);\necho(nothing);\n", document: Self.document, executable: Self.executable)
        guard case .rendered = result.outcome else {
            Issue.record("didn't render: \(result.outcome)")
            return
        }
        #expect(result.messages.lined.map(\.line) == [2])
    }

    @Test(.enabled(if: GoldenAnswers.openSCADIsPinned, "OpenSCAD \(OpenSCADVersion.required) isn't installed in /Applications"))
    func aSyntaxErrorFailsWithItsLine() async {
        let result = await render("cube(1)\nsphere(;\n", document: Self.document)
        guard case .failed(let reason) = result else {
            Issue.record("didn't fail: \(result)")
            return
        }
        #expect(reason.contains("Box.scad"))
        #expect(reason.contains("line 2"))
    }

    @Test(.enabled(if: GoldenAnswers.openSCADIsPinned, "OpenSCAD \(OpenSCADVersion.required) isn't installed in /Applications"))
    func anEmptyModelSaysSo() async {
        guard case .empty = await render("x = 1;\n") else {
            Issue.record("not reported empty")
            return
        }
    }

    @Test(.enabled(if: GoldenAnswers.openSCADIsPinned, "OpenSCAD \(OpenSCADVersion.required) isn't installed in /Applications"))
    func cancellingStopsTheRender() async {
        let slow = "for (i = [0:200]) translate([i, 0, 0]) sphere(r = 1, $fn = 200);\n"
        let task = Task { await render(slow) }
        try? await Task.sleep(for: .milliseconds(300))
        task.cancel()
        #expect(await task.value == .stopped)
    }
}
