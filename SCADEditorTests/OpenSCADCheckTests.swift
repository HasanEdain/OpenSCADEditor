import AppKit
import Foundation
import Testing
@testable import SCADEditor

/// Whether the chosen OpenSCAD can render, and what Render says when it
/// can't: each status from the install's facts and its `--version`.
@Suite("OpenSCAD — finding out whether the chosen one can render")
struct OpenSCADCheckTests {

    private static let executable = URL(filePath: "/Applications/OpenSCAD.app/Contents/MacOS/OpenSCAD")

    private func status(exists: Bool = true, quarantined: Bool = false,
                        answer: Result<ProcessResult, CocoaError> = .success(reply("OpenSCAD version 2026.10.31\n")))
        async -> OpenSCADStatus {
        await OpenSCADCheck.status(executable: Self.executable, exists: exists, isQuarantined: quarantined) { _, arguments in
            #expect(arguments == ["--version"])
            return try answer.get()
        }
    }

    private static func reply(_ output: String, exit: Int32? = 0) -> ProcessResult {
        ProcessResult(exitCode: exit, output: output, duration: .milliseconds(30))
    }

    @Test func theRequiredVersionIsReady() async {
        #expect(await status() == .ready(version: OpenSCADVersion.required))
    }

    @Test func anotherVersionIsNamedAndRefused() async {
        #expect(await status(answer: .success(Self.reply("OpenSCAD version 2021.01.01\n"))) == .wrongVersion(found: "2021.01.01"))
    }

    @Test func noVersionLineIsAVersionNotKnown() async {
        #expect(await status(answer: .success(Self.reply("something else\n"))) == .wrongVersion(found: nil))
    }

    @Test func aFailedOrStoppedRunWontRun() async {
        #expect(await status(answer: .success(Self.reply("", exit: 1))) == .wontRun)
        #expect(await status(answer: .success(Self.reply("", exit: nil))) == .wontRun)          // stopped, timed out
    }

    @Test func aLaunchThatThrowsWontRun() async {
        #expect(await status(answer: .failure(CocoaError(.executableNotLoadable))) == .wontRun)
    }

    /// Neither is run: an app with no tool isn't OpenSCAD, and a quarantined one can't launch.
    @Test func noToolOrQuarantineIsSaidWithoutRunning() async {
        let never: Result<ProcessResult, CocoaError> = .failure(CocoaError(.featureUnsupported))
        #expect(await status(exists: false, answer: never) == .notOpenSCAD)
        #expect(await status(quarantined: true, answer: never) == .quarantined)
    }

    @Test(arguments: [OpenSCADStatus.notChosen, .notOpenSCAD, .wrongVersion(found: "2021.01.01"),
                      .wrongVersion(found: nil), .wontRun, .quarantined])
    func everyRefusalNamesTheVersionNeededOrHowToFixIt(_ status: OpenSCADStatus) {
        #expect(!status.isReady)
        #expect(status.message.contains(OpenSCADVersion.required) || status == .quarantined)
        if status == .quarantined { #expect(status.message.contains("Finder")) }
    }

    @Test func theDownloadPageIsAURL() {
        #expect(URL(string: OpenSCADStatus.downloadPage)?.scheme == "https")
    }

    /// The real one, where it is installed: what Render will find.
    @Test(.enabled(if: GoldenAnswers.openSCADIsPinned, "OpenSCAD \(OpenSCADVersion.required) isn't installed in /Applications"))
    func theInstalledOpenSCADIsReady() async {
        #expect(await OpenSCADCheck.status(of: OpenSCADInstall(bundleURL: GoldenAnswers.openSCADApp))
                == .ready(version: OpenSCADVersion.required))
    }

    @MainActor
    @Test func renderIsModelRenderOnF6() throws {
        let model = try #require(NSApp.mainMenu?.items.first { $0.title == "Model" }?.submenu)
        let render = try #require(model.items.first { $0.title == RenderControls.title })
        #expect(KeyEquivalentText.text(key: render.keyEquivalent, modifiers: render.keyEquivalentModifierMask) == "F6")
    }
}
