import Foundation
import Testing
@testable import SCADEditor

@Suite("OpenSCADArguments — the command lines passed to OpenSCAD")
struct OpenSCADArgumentsTests {

    @Test func versionAsksForTheVersion() {
        #expect(OpenSCADArguments.version() == ["--version"])
    }

    @Test(arguments: RenderBackend.allCases)
    func renderNamesTheBackendFormatAndPaths(_ backend: RenderBackend) {
        let input = URL(filePath: "/tmp/in put/é.scad")
        let output = URL(filePath: "/tmp/out.stl")
        #expect(OpenSCADArguments.render(input: input, output: output, backend: backend) == [
            "--backend=\(backend.rawValue)", "--export-format=asciistl",
            "-o", "/tmp/out.stl", "/tmp/in put/é.scad",
        ])
    }
}
