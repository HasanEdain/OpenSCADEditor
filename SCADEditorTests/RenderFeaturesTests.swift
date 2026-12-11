import Foundation
import Synchronization
import Testing
@testable import SCADEditor

/// Renders with OpenSCAD's experimental features: the ones its preferences
/// turn on are enabled, and a render that needed one OpenSCAD didn't have
/// says which built-ins asked for it.
@Suite("Render — OpenSCAD's experimental features", .serialized, .timeLimit(.minutes(2)))
struct RenderFeaturesTests {

    private static let executable = GoldenAnswers.openSCADApp.appending(path: "Contents/MacOS/OpenSCAD")
    /// A file using `object()` and `has_key()`, of `object-function`.
    private static let usesObject = "o = object(a = 1);\nassert(has_key(o, \"a\"));\ncube(1);\n"

    // MARK: Arguments

    @Test func eachFeatureIsEnabledBeforeTheFiles() {
        let arguments = OpenSCADArguments.render(input: .file(URL(filePath: "/tmp/in.scad")), output: URL(filePath: "/tmp/out.stl"),
                                                 backend: .manifold, features: ["import-function", "object-function"])
        #expect(arguments == ["--backend=manifold", "--export-format=binstl",
                              "--enable=import-function", "--enable=object-function",
                              "-o", "/tmp/out.stl", "/tmp/in.scad"])
    }

    @Test func noFeaturesAddNothing() {
        let arguments = OpenSCADArguments.render(input: .file(URL(filePath: "/tmp/in.scad")), output: URL(filePath: "/tmp/out.stl"),
                                                 backend: .manifold, features: [])
        #expect(!arguments.contains { $0.hasPrefix("--enable") })
    }

    // MARK: OpenSCAD's not-enabled message

    @Test func notEnabledBuiltinsAreReadOnceEachInOrder() {
        let output = """
            WARNING: Experimental builtin function 'import' is not enabled in file Kitchen.scad, line 9
            WARNING: Ignoring unknown function 'import' in file Kitchen.scad, line 9
            WARNING: Experimental builtin function 'has_key' is not enabled in file CouponFrame.scad, line 216
            WARNING: Experimental builtin module 'roof' is not enabled in file Kitchen.scad, line 12
            WARNING: Experimental builtin function 'import' is not enabled in file Kitchen.scad, line 30
            """
        #expect(OpenSCADFeatures.notEnabled(in: output) == ["import", "has_key", "roof"])
    }

    @Test(arguments: ["", "ECHO: 1\n", "WARNING: Ignoring unknown function 'frob' in file a.scad, line 1\n",
                      "Experimental builtin function '' is not enabled"])
    func outputWithoutTheMessageNamesNothing(_ output: String) {
        #expect(OpenSCADFeatures.notEnabled(in: output).isEmpty)
    }

    // MARK: A render, with a stand-in OpenSCAD

    @Test func aRenderPassesItsFeaturesAndReportsWhatWasMissing() async {
        let passed = Mutex<[String]>([])
        let result = await RenderJob.run("cube(1);", document: nil, executable: URL(filePath: "/tmp/OpenSCAD"),
                                         features: ["roof"]) { launch in
            passed.withLock { $0 = launch.arguments }
            return ProcessResult(exitCode: 1, output: "WARNING: Experimental builtin function 'object' is not enabled in file a.scad, line 1\nCurrent top level object is empty.\n",
                                 duration: .milliseconds(50))
        }
        #expect(passed.withLock { $0 }.contains("--enable=roof"))
        #expect(result.notEnabled == ["object"])
    }

    // MARK: Through the pinned OpenSCAD

    @Test(.enabled(if: GoldenAnswers.openSCADIsPinned, "OpenSCAD \(OpenSCADVersion.required) isn't installed in /Applications"))
    func withoutTheFeatureOpenSCADSaysWhichBuiltinsNeededIt() async {
        let result = await RenderJob.run(Self.usesObject, document: nil, executable: Self.executable)
        #expect(result.notEnabled == ["object", "has_key"])
    }

    @Test(.enabled(if: GoldenAnswers.openSCADIsPinned, "OpenSCAD \(OpenSCADVersion.required) isn't installed in /Applications"))
    func withTheFeatureTheFileRenders() async {
        let result = await RenderJob.run(Self.usesObject, document: nil, executable: Self.executable,
                                         features: ["object-function"])
        #expect(result.notEnabled.isEmpty)
        guard case .rendered = result.outcome else {
            Issue.record("not rendered: \(result.outcome)")
            return
        }
    }
}
