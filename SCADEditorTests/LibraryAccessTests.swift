import Foundation
import Testing
@testable import SCADEditor

/// A `use` or `include` the app can't read is found with the folder that
/// would cover it; granting a folder opens it and has documents analysed
/// again; removing it closes it.
@MainActor
@Suite("Library access — asking for, granting and removing folders")
struct LibraryAccessTests {

    @Test func aReferenceThatNeedsAccessIsFoundWithItsFolder() async {
        let files = MemoryLoader(files: ["/m/doc.scad": "é = 1;\nuse <lib/parts.scad>\ninclude <ok.scad>", "/m/ok.scad": ""],
                                 locked: ["/m/lib/parts.scad"])
        let text = files.files["/m/doc.scad"] ?? ""
        let result = await EditorAnalysis.make(SourceText(text, file: SourceFileID(URL(filePath: "/m/doc.scad"))),
                                               libraries: LibraryContext(loader: files, cache: UsedFileCache()))
        let needs = result.accessNeeds
        #expect(needs.map(\.name) == ["lib/parts.scad"])
        #expect(needs.first?.location == (text as NSString).range(of: "<lib/parts.scad>").location)
        #expect(needs.first?.folder.path(percentEncoded: false).hasSuffix("/m/lib/") == true)
        #expect(needs.first?.message == "Can't read lib/parts.scad without access to “lib”")
    }

    @Test func aDocumentWithEverythingReadableNeedsNothing() async {
        let files = MemoryLoader(files: ["/m/doc.scad": "use <ok.scad>", "/m/ok.scad": ""])
        let result = await EditorAnalysis.make(SourceText("use <ok.scad>", file: SourceFileID(URL(filePath: "/m/doc.scad"))),
                                               libraries: LibraryContext(loader: files, cache: UsedFileCache()))
        #expect(result.accessNeeds.isEmpty)
    }

    private func scratch() throws -> (LibraryAccess, URL) {
        let suite = "LibraryAccessTests.\(UUID().uuidString)"
        let defaults = try #require(UserDefaults(suiteName: suite))
        let folder = FileManager.default.temporaryDirectory.appending(path: suite, directoryHint: .isDirectory)
        try FileManager.default.createDirectory(at: folder, withIntermediateDirectories: true)
        return (LibraryAccess(store: GrantedFolderStore(defaults: defaults)), folder)
    }

    @Test func grantingOpensTheFolderAndAsksForAnalysisAgain() throws {
        let (access, folder) = try scratch()
        #expect(access.grantedFolders.isEmpty)
        try access.grant(folder)
        #expect(access.grantedFolders.map(\.standardizedFileURL) == [folder.standardizedFileURL])
        #expect(access.grantsVersion == 1)
        // Granting one inside it opens nothing more.
        let inside = folder.appending(path: "inside", directoryHint: .isDirectory)
        try FileManager.default.createDirectory(at: inside, withIntermediateDirectories: true)
        try access.grant(inside)
        #expect(access.grantedFolders.count == 1)
    }

    @Test func removingClosesTheFolderAndForgetsIt() throws {
        let (access, folder) = try scratch()
        try access.grant(folder)
        access.revoke(folder)
        #expect(access.grantedFolders.isEmpty)
        #expect(access.grantsVersion == 2)
    }
}
