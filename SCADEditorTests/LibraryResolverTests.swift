import Foundation
import Testing
@testable import SCADEditor

/// Finding a `use` or `include`'s file as OpenSCAD 2026.10.31 does, over a
/// made-up file system, and the folder to suggest when the app may not read it.
@Suite("Library search — OpenSCAD's order, and the grant that covers a file")
struct LibraryResolverTests {

    private static let home = URL(filePath: "/Users/u", directoryHint: .isDirectory)
    private static let bundle = URL(filePath: "/Applications/OpenSCAD.app", directoryHint: .isDirectory)
    private static let document = URL(filePath: "/Users/u/Models/Stove/parts/Door.scad")

    /// A resolver over files that exist with the given status; others are missing.
    private func resolver(_ files: [String: FileStatus], environment: [String: String] = [:]) -> LibraryResolver {
        let path = LibrarySearchPath(environment: environment, home: Self.home, openscad: Self.bundle)
        return LibraryResolver(searchPath: path) { files[$0.path(percentEncoded: false)] ?? .missing }
    }

    private func url(_ path: String) -> URL { URL(filePath: path) }
    private func folder(_ path: String) -> URL { URL(filePath: path, directoryHint: .isDirectory) }

    @Test func theSearchPathIsOpenSCADs() {
        let path = LibrarySearchPath(environment: ["OPENSCADPATH": "/a:/b"], home: Self.home, openscad: Self.bundle)
        #expect(path.folders.map { $0.path(percentEncoded: false) } == [
            "/a/", "/b/", "/Users/u/Documents/OpenSCAD/libraries/", "/Applications/OpenSCAD.app/Contents/Resources/libraries/",
        ])
        let noOpenSCAD = LibrarySearchPath(environment: [:], home: Self.home, openscad: nil)
        #expect(noOpenSCAD.folders.count == 1)
    }

    /// Given to OpenSCAD as `OPENSCADPATH`, in the same order.
    @Test func theSearchPathIsGivenToOpenSCADInOrder() {
        let path = LibrarySearchPath(environment: ["OPENSCADPATH": "/a"], home: Self.home, openscad: Self.bundle)
        #expect(path.environment == ["OPENSCADPATH": "/a/:/Users/u/Documents/OpenSCAD/libraries/:/Applications/OpenSCAD.app/Contents/Resources/libraries/"])
        #expect(LibrarySearchPath(folders: []).environment == ["OPENSCADPATH": ""])
    }

    @Test func theDocumentsFolderComesFirst() {
        let files = ["/Users/u/Models/Stove/parts/lib.scad": FileStatus.readable,
                     "/Users/u/Documents/OpenSCAD/libraries/lib.scad": .readable]
        #expect(resolver(files).resolve("lib.scad", from: Self.document) == .found(url("/Users/u/Models/Stove/parts/lib.scad")))
    }

    @Test func thenOPENSCADPATHThenTheUserLibraryThenOpenSCADsOwn() {
        let env = ["OPENSCADPATH": "/env"]
        let all: [String: FileStatus] = ["/env/x.scad": .readable, "/Users/u/Documents/OpenSCAD/libraries/x.scad": .readable,
                                         "/Applications/OpenSCAD.app/Contents/Resources/libraries/x.scad": .readable]
        #expect(resolver(all, environment: env).resolve("x.scad", from: Self.document) == .found(url("/env/x.scad")))
        var user = all
        user["/env/x.scad"] = nil
        #expect(resolver(user, environment: env).resolve("x.scad", from: Self.document)
                == .found(url("/Users/u/Documents/OpenSCAD/libraries/x.scad")))
        let bundled = ["/Applications/OpenSCAD.app/Contents/Resources/libraries/MCAD/units.scad": FileStatus.readable]
        #expect(resolver(bundled).resolve("MCAD/units.scad", from: Self.document)
                == .found(url("/Applications/OpenSCAD.app/Contents/Resources/libraries/MCAD/units.scad")))
    }

    @Test func aParentFolderReferenceSuggestsTheFolderHoldingBoth() {
        let files = ["/Users/u/Models/Stove/lib/Pieces.scad": FileStatus.needsAccess]
        #expect(resolver(files).resolve("../lib/Pieces.scad", from: Self.document)
                == .needsAccess(url("/Users/u/Models/Stove/lib/Pieces.scad"), suggesting: folder("/Users/u/Models/Stove")))
        let deeper = ["/Users/u/Models/common/config.scad": FileStatus.needsAccess]
        #expect(resolver(deeper).resolve("../../common/config.scad", from: Self.document)
                == .needsAccess(url("/Users/u/Models/common/config.scad"), suggesting: folder("/Users/u/Models")))
    }

    @Test func aSameFolderOrSubfolderReferenceSuggestsTheDocumentsFolder() {
        let same = ["/Users/u/Models/Stove/parts/Hinge.scad": FileStatus.needsAccess]
        #expect(resolver(same).resolve("Hinge.scad", from: Self.document)
                == .needsAccess(url("/Users/u/Models/Stove/parts/Hinge.scad"), suggesting: folder("/Users/u/Models/Stove/parts")))
        let sub = ["/Users/u/Models/Stove/parts/lib/a.scad": FileStatus.needsAccess]
        #expect(resolver(sub).resolve("lib/a.scad", from: Self.document)
                == .needsAccess(url("/Users/u/Models/Stove/parts/lib/a.scad"), suggesting: folder("/Users/u/Models/Stove/parts")))
    }

    @Test func aLibraryFileSuggestsItsLibraryFolder() {
        let files = ["/Users/u/Documents/OpenSCAD/libraries/BOSL2/std.scad": FileStatus.needsAccess]
        #expect(resolver(files).resolve("BOSL2/std.scad", from: Self.document)
                == .needsAccess(url("/Users/u/Documents/OpenSCAD/libraries/BOSL2/std.scad"),
                                suggesting: folder("/Users/u/Documents/OpenSCAD/libraries")))
    }

    /// The first folder holding the file wins even when the app may not read
    /// it: that is the file OpenSCAD outside the sandbox would read.
    @Test func anUnreadableEarlierFileWinsOverAReadableLaterOne() {
        let files: [String: FileStatus] = ["/Users/u/Models/Stove/parts/lib.scad": .needsAccess,
                                           "/Users/u/Documents/OpenSCAD/libraries/lib.scad": .readable]
        #expect(resolver(files).resolve("lib.scad", from: Self.document)
                == .needsAccess(url("/Users/u/Models/Stove/parts/lib.scad"), suggesting: folder("/Users/u/Models/Stove/parts")))
    }

    @Test func aFileNoFolderHoldsIsMissing() {
        #expect(resolver([:]).resolve("nothere.scad", from: Self.document) == .missing)
        #expect(resolver([:]).resolve("", from: Self.document) == .missing)
    }

    @Test func anAbsolutePathIsLookedForOnlyThere() {
        let files = ["/Shared/lib.scad": FileStatus.needsAccess, "/Users/u/Documents/OpenSCAD/libraries/Shared/lib.scad": .readable]
        #expect(resolver(files).resolve("/Shared/lib.scad", from: Self.document)
                == .needsAccess(url("/Shared/lib.scad"), suggesting: folder("/Shared")))
    }

    @Test func foldersContainTheirInsides() {
        #expect(LibraryResolver.contains(folder("/a/b"), url("/a/b/c.scad")))
        #expect(LibraryResolver.contains(folder("/a/b"), folder("/a/b")))
        #expect(!LibraryResolver.contains(folder("/a/b"), url("/a/bc/d.scad")))
        #expect(!LibraryResolver.contains(folder("/a/b"), folder("/a")))
    }

    @Test func openErrorsMeanMissingOrNeedsAccess() {
        #expect(FileStatus(openError: ENOENT) == .missing)
        #expect(FileStatus(openError: ENOTDIR) == .missing)
        #expect(FileStatus(openError: EPERM) == .needsAccess)
        #expect(FileStatus(openError: EACCES) == .needsAccess)
    }
}
