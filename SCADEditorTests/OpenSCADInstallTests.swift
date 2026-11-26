import Foundation
import Testing
@testable import SCADEditor

@Suite("OpenSCADInstall — facts about a located OpenSCAD")
struct OpenSCADInstallTests {

    @Test func theExecutableIsInsideTheBundle() {
        let install = OpenSCADInstall(bundleURL: URL(filePath: "/Applications/OpenSCAD.app", directoryHint: .isDirectory))
        #expect(install.executableURL.path(percentEncoded: false) == "/Applications/OpenSCAD.app/Contents/MacOS/OpenSCAD")
    }

    @Test func aMissingBundleHasNoExecutable() {
        let install = OpenSCADInstall(bundleURL: FileManager.default.temporaryDirectory.appending(path: "Missing.app"))
        #expect(!install.hasExecutable)
        #expect(!install.isQuarantined)
    }

    @Test func aSystemToolIsNotQuarantined() {
        #expect(!OpenSCADInstall.hasQuarantine(URL(filePath: "/bin/sh")))
    }

    // The sandbox quarantines every file the app writes, and won't let the
    // app set or clear the attribute, so a fresh file is the quarantined case.
    @Test func aFileTheSandboxedAppWritesIsQuarantined() throws {
        let file = FileManager.default.temporaryDirectory.appending(path: "quarantine-\(UUID().uuidString)")
        try Data("x".utf8).write(to: file)
        defer { try? FileManager.default.removeItem(at: file) }
        #expect(OpenSCADInstall.hasQuarantine(file))
    }
}
