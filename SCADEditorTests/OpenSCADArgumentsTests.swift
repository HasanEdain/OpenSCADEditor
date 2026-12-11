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
        #expect(OpenSCADArguments.render(input: .file(input), output: output, backend: backend) == [
            "--backend=\(backend.rawValue)", "--export-format=binstl",
            "-o", "/tmp/out.stl", "/tmp/in put/é.scad",
        ])
    }

    @Test func standardInputIsADash() {
        let arguments = OpenSCADArguments.render(input: .standardInput, output: URL(filePath: "/tmp/out.stl"), backend: .manifold)
        #expect(arguments.last == "-")
    }
}
