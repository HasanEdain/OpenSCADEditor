import Foundation
import Testing
@testable import SCADEditor

/// A file a render couldn't read: found in OpenSCAD's words for each way it
/// reads one, kept only when it exists but needs access, offered with the
/// folder that covers it and the document, and given as a failure's reason.
@Suite("Render — files it couldn't read")
struct UnreadFileTests {

    private static let document = URL(filePath: "/m/Kitchen/Kitchen.scad")

    /// As OpenSCAD 2026.10.31 printed them for unreadable files.
    private static let printed = """
        WARNING: Could not read file '/m/Kitchen/Kitchen.json' in file Kitchen.scad, line 9
        WARNING: Can't open import file '/m/parts/a.stl', import() at line 2
        ERROR: Can't open file '/m/parts/b.svg', import() at line 3
        WARNING: The file '/m/maps/c.dat' couldn't be opened.
        WARNING: Ignoring unknown variable "u" in file Kitchen.scad, line 4
        """

    private func found(_ output: String, document: URL? = document,
                       missing: Set<String> = []) -> [UnreadFile] {
        UnreadFile.found(in: output, document: document) { missing.contains($0.path(percentEncoded: false)) ? .missing : .needsAccess }
    }

    @Test func eachWayOpenSCADSaysItIsFoundInOrder() {
        #expect(found(Self.printed).map { $0.file.path(percentEncoded: false) }
                == ["/m/Kitchen/Kitchen.json", "/m/parts/a.stl", "/m/parts/b.svg", "/m/maps/c.dat"])
    }

    @Test func theFolderOfferedCoversTheFileAndTheDocument() {
        let folders = found(Self.printed).map { $0.folder.path(percentEncoded: false) }
        #expect(folders == ["/m/Kitchen/", "/m/", "/m/", "/m/"])
        #expect(found(Self.printed).first?.message == "Can't read Kitchen.json without access to “Kitchen”")
    }

    @Test func unsavedTheFolderOfferedIsTheFilesOwn() {
        #expect(found(Self.printed, document: nil).first?.folder.path(percentEncoded: false) == "/m/Kitchen/")
    }

    @Test func aMissingFileIsntOffered() {
        #expect(found(Self.printed, missing: ["/m/parts/a.stl"]).count == 3)
    }

    @Test func aFileReadTwiceIsOfferedOnce() {
        let twice = "WARNING: Could not read file '/m/a.json' in file K.scad, line 1\n"
            + "WARNING: Could not read file '/m/a.json' in file K.scad, line 2\n"
        #expect(found(twice).count == 1)
    }

    @Test func otherMessagesAndNoneFindNothing() {
        #expect(found("WARNING: Ignoring unknown variable \"u\" in file K.scad, line 4\n").isEmpty)
        #expect(found("").isEmpty)
    }

    @Test func aNonASCIIPathIsRead() {
        #expect(found("WARNING: Could not read file '/m/Küche/é.json' in file K.scad, line 1\n")
            .first?.file.lastPathComponent == "é.json")
    }

    // MARK: The failure's reason

    private func outcome(_ output: String, exit: Int32) -> RenderOutcome {
        RenderJob.outcome(of: ProcessResult(exitCode: exit, output: output, duration: .milliseconds(5)),
                          mesh: URL(filePath: "/tmp/Render-X/none.stl"), documentName: "Kitchen.scad")
    }

    /// Kitchen's: the assert failed on what the unread file would have held.
    @Test func anUnreadFileIsTheReasonOverTheErrorAfterIt() {
        let read = "WARNING: Could not read file '/m/Kitchen/Kitchen.json' in file <stdin>, line 9"
        let printed = read + "\nERROR: Assertion 'has_key(contents, kind)' failed in file ../lib/F.scad, line 216\n"
        #expect(outcome(printed, exit: 1) == .failed(reason: read.replacingOccurrences(of: "<stdin>", with: "Kitchen.scad")))
    }

    @Test func anUnreadFileIsTheReasonWhenOpenSCADExitsWithNoError() {
        let read = "WARNING: The file '/m/c.dat' couldn't be opened."
        #expect(outcome(read + "\nsomething else\n", exit: 2) == .failed(reason: read))
    }

    @Test func withoutAnUnreadFileTheErrorIsTheReason() {
        let error = "ERROR: Assertion 'false' failed in file Kitchen.scad, line 1"
        #expect(outcome("WARNING: Ignoring unknown variable \"u\" in file <stdin>, line 4\n" + error + "\n", exit: 1)
                == .failed(reason: error))
    }

    @Test func anUnreadFileAloneDoesntFailARenderThatMadeNothing() {
        // Only an unread STL: OpenSCAD carries on, and the model is empty.
        let printed = "WARNING: Can't open import file '/m/a.stl', import() at line 1\nCurrent top level object is empty.\n"
        #expect(outcome(printed, exit: 1) == .empty(duration: .milliseconds(5)))
    }

    // MARK: Through the pinned OpenSCAD

    /// A JSON file the sandbox can't read (here, by its mode) is offered,
    /// and is the reason the assert on it failed.
    @Test(.enabled(if: GoldenAnswers.openSCADIsPinned, "OpenSCAD \(OpenSCADVersion.required) isn't installed in /Applications"))
    func aRenderOffersTheFileItCouldntRead() async throws {
        let folder = FileManager.default.temporaryDirectory.appending(path: "Unread-\(UUID().uuidString)", directoryHint: .isDirectory)
        try FileManager.default.createDirectory(at: folder, withIntermediateDirectories: true)
        defer { try? FileManager.default.removeItem(at: folder) }
        let json = folder.appending(path: "Kit.json")
        try Data(#"{"a": 1}"#.utf8).write(to: json)
        try FileManager.default.setAttributes([.posixPermissions: 0], ofItemAtPath: json.path(percentEncoded: false))
        let executable = GoldenAnswers.openSCADApp.appending(path: "Contents/MacOS/OpenSCAD")
        let result = await RenderJob.run("kit = import(\"Kit.json\");\nassert(kit != undef);\ncube(1);\n",
                                         document: folder.appending(path: "Kit.scad"), executable: executable,
                                         features: ["import-function"])
        #expect(result.unreadFiles.map(\.file.lastPathComponent) == ["Kit.json"])
        guard case .failed(let reason) = result.outcome else {
            Issue.record("not failed: \(result.outcome)")
            return
        }
        #expect(reason.hasPrefix("WARNING: Could not read file"))
    }
}
