import Foundation
import Testing
@testable import SCADEditor

/// A JSON file `import()` can't read without a grant is asked for on the
/// document's own line leading to it, as a `use` or `include` is.
struct ImportAccessNeedTests {

    private static let features: Set<String> = ["import-function"]

    /// The access needs of `text` as the document at `path`, read through
    /// `files` with `locked` needing a grant.
    private static func needs(_ text: String, at path: String? = "/m/doc.scad", _ files: [String: String] = [:],
                              locked: Set<String>, features: Set<String> = features) async -> [AccessNeed] {
        let loader = MemoryLoader(files: files, locked: locked)
        let source = SourceText(text, file: path.map { SourceFileID(URL(filePath: $0)) } ?? .unsaved)
        return await EditorAnalysis.make(source, libraries: LibraryContext(loader: loader, cache: UsedFileCache()),
                                         features: features).accessNeeds
    }

    @Test func anImportInTheDocumentIsAskedForOnItsCall() async {
        let text = "cube(1);\nk = import(\"data/k.json\");\n"
        let found = await Self.needs(text, locked: ["/m/data/k.json"])
        #expect(found.map(\.name) == ["data/k.json"])
        #expect(found.first?.location == (text as NSString).range(of: "import(").location)
        #expect(found.first?.folder.path(percentEncoded: false) == "/m/")
        #expect(found.first?.neededBy == nil)
        #expect(found.first?.message == "Can't read data/k.json without access to “m”")
    }

    @Test func theFolderAskedForHoldsBothTheDocumentAndTheFile() async {
        let found = await Self.needs("k = import(\"../shared/k.json\");\n", locked: ["/shared/k.json"])
        #expect(found.first?.folder.path(percentEncoded: false) == "/")
    }

    @Test func anImportInAUsedFileIsAskedForOnTheDocumentsUseLine() async {
        let text = "use <lib/Frame.scad>\necho(rows());\n"
        let found = await Self.needs(text, ["/m/lib/Frame.scad": "function rows() = import(\"../k.json\");\n"],
                                     locked: ["/m/k.json"])
        #expect(found.map(\.name) == ["../k.json"])
        #expect(found.first?.location == (text as NSString).range(of: "<lib/Frame.scad>").location)
        #expect(found.first?.neededBy?.name == "Frame.scad")
    }

    @Test func aFileIsAskedForOnceALine() async {
        let text = "a = [import(\"k.json\"), import(\"k.json\")];\nb = import(\"k.json\");\n"
        let found = await Self.needs(text, locked: ["/m/k.json"])
        #expect(found.count == 2)
        #expect(Set(found.map(\.location)).count == 2)
    }

    @Test func aMissingFileOrAFeatureOffAsksForNothing() async {
        #expect(await Self.needs("k = import(\"k.json\");\n", locked: []).isEmpty)
        #expect(await Self.needs("k = import(\"k.json\");\n", locked: ["/m/k.json"], features: []).isEmpty)
    }

    @Test func anUnsavedDocumentAsksForTheFilesOwnFolder() async {
        let found = await Self.needs("k = import(\"/data/k.json\");\n", at: nil, locked: ["/data/k.json"])
        #expect(found.first?.folder.path(percentEncoded: false).hasSuffix("/data/") == true)
    }
}
