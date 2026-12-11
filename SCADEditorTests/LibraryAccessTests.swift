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

    /// The document at `path`'s access needs, read through `files`.
    private func needs(_ path: String, _ files: MemoryLoader) async -> [AccessNeed] {
        let source = SourceText(files.files[path] ?? "", file: SourceFileID(URL(filePath: path)))
        return await EditorAnalysis.make(source, libraries: LibraryContext(loader: files, cache: UsedFileCache())).accessNeeds
    }

    @Test func aNeedInAUsedFileIsOfferedOnTheDocumentsLineLeadingToIt() async {
        let text = "use <lib/Table.scad>\ncube(1);"
        let files = MemoryLoader(files: ["/m/doc.scad": text, "/m/lib/Table.scad": "use <../libs/Hasan.scad>"],
                                 locked: ["/m/libs/Hasan.scad"])
        let found = await needs("/m/doc.scad", files)
        #expect(found.map(\.name) == ["../libs/Hasan.scad"])
        #expect(found.first?.location == (text as NSString).range(of: "<lib/Table.scad>").location)
        #expect(found.first?.neededBy?.name == "Table.scad")
        #expect(found.first?.message == "Can't read ../libs/Hasan.scad, needed by Table.scad, without access to “libs”")
    }

    @Test func aNeedTwoFilesDeepThroughAnIncludeIsFound() async {
        let files = MemoryLoader(files: ["/m/doc.scad": "include <a.scad>", "/m/a.scad": "use <b.scad>",
                                         "/m/b.scad": "include <x/c.scad>"],
                                 locked: ["/m/x/c.scad"])
        let found = await needs("/m/doc.scad", files)
        #expect(found.map(\.name) == ["x/c.scad"])
        #expect(found.first?.neededBy?.name == "b.scad")
        #expect(found.first?.location == ("include <a.scad>" as NSString).range(of: "<a.scad>").location)
    }

    @Test func filesUsingEachOtherAreFollowedOnceAndAFileIsAskedForOnce() async {
        // a and b use each other and both use the locked file: one marker.
        let files = MemoryLoader(files: ["/m/doc.scad": "use <a.scad>",
                                         "/m/a.scad": "use <b.scad>\nuse <x/c.scad>",
                                         "/m/b.scad": "use <a.scad>\nuse <x/c.scad>"],
                                 locked: ["/m/x/c.scad"])
        let found = await needs("/m/doc.scad", files)
        #expect(found.count == 1)
        #expect(found.first?.file.path(percentEncoded: false) == "/m/x/c.scad")
    }

    @Test func eachOfTheDocumentsLinesOffersWhatItLeadsTo() async {
        // The document names the file itself and also reaches it through a.
        let text = "use <x/c.scad>\nuse <a.scad>"
        let files = MemoryLoader(files: ["/m/doc.scad": text, "/m/a.scad": "use <x/c.scad>"],
                                 locked: ["/m/x/c.scad"])
        let found = await needs("/m/doc.scad", files)
        #expect(found.map(\.location) == ["<x/c.scad>", "<a.scad>"].map { (text as NSString).range(of: $0).location })
        #expect(found.map(\.neededBy?.name) == [nil, "a.scad"])
    }

    @Test func aDocumentUsingItselfEndsAndNeedsNothing() async {
        let files = MemoryLoader(files: ["/m/doc.scad": "use <doc.scad>"])
        #expect(await needs("/m/doc.scad", files).isEmpty)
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
