import Testing
@testable import SCADEditor

@Suite("OpenSCADVersion — reading --version output")
struct OpenSCADVersionTests {

    @Test func readsTheVersionLine() {
        #expect(OpenSCADVersion.parse("OpenSCAD version 2026.10.31\n") == "2026.10.31")
    }

    @Test func ignoresABuildSuffix() {
        #expect(OpenSCADVersion.parse("OpenSCAD version 2026.10.31.ai12345 (git c7ebb675)") == "2026.10.31")
    }

    @Test func findsTheLineAmongOthers() {
        #expect(OpenSCADVersion.parse("Warning: something\nOpenSCAD version 2021.01.05\n") == "2021.01.05")
    }

    @Test(arguments: ["", "OpenSCAD version", "OpenSCAD version 2021.01", "version 2026.10.31", "openscad version 2026.10.31"])
    func refusesOutputWithNoVersion(_ output: String) {
        #expect(OpenSCADVersion.parse(output) == nil)
    }

    @Test func supportsOnlyTheRequiredVersion() {
        #expect(OpenSCADVersion.isSupported("OpenSCAD version 2026.10.31"))
        #expect(!OpenSCADVersion.isSupported("OpenSCAD version 2021.01.05"))
        #expect(!OpenSCADVersion.isSupported(""))
    }
}
