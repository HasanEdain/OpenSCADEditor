import Foundation
import Testing
@testable import SCADEditor

/// The rules behind the permission rows: how a folder is shown, and
/// whether OpenSCAD's library folder is offered and granted.
struct PermissionRowRulesTests {

    private static let home = URL(filePath: "/Users/me/", directoryHint: .isDirectory)

    @Test(arguments: [
        ("/Users/me/Documents/HasanCreates/Furniture/lib/", "~/Documents/HasanCreates/Furniture/lib"),
        ("/Users/me/Documents", "~/Documents"),
        ("/Users/me/", "~"),
        ("/Users/me/Documents/../Desktop/", "~/Desktop"),
        ("/Users/meagain/Documents/", "/Users/meagain/Documents"),
        ("/Users/", "/Users"),
        ("/Volumes/Projects/", "/Volumes/Projects"),
        ("/", "/"),
        ("/Users/me/Dokumente/Möbel/", "~/Dokumente/Möbel"),
    ])
    func aFolderIsShownFromTheHomeFolder(_ path: String, _ shown: String) {
        #expect(HomeRelativePath.text(for: URL(filePath: path), home: Self.home) == shown)
    }

    @Test func theLibraryFolderIsBelowTheHomeFolder() {
        #expect(OpenSCADLibraryFolder.url(home: Self.home).path(percentEncoded: false)
                == "/Users/me/Documents/OpenSCAD/libraries/")
    }

    @Test func aMissingLibraryFolderIsNotOffered() {
        let folder = OpenSCADLibraryFolder.url(home: Self.home)
        #expect(OpenSCADLibraryFolder.state(of: folder, status: .missing, granted: [Self.home]) == .absent)
    }

    @Test(arguments: [FileStatus.readable, .needsAccess])
    func anExistingFolderIsGrantedOnlyThroughAGrantHoldingIt(_ status: FileStatus) {
        let folder = OpenSCADLibraryFolder.url(home: Self.home)
        let documents = Self.home.appending(path: "Documents", directoryHint: .isDirectory)
        #expect(OpenSCADLibraryFolder.state(of: folder, status: status, granted: []) == .notGranted)
        #expect(OpenSCADLibraryFolder.state(of: folder, status: status,
                                            granted: [Self.home.appending(path: "Desktop")]) == .notGranted)
        #expect(OpenSCADLibraryFolder.state(of: folder, status: status,
                                            granted: [folder.appending(path: "BOSL2")]) == .notGranted)
        #expect(OpenSCADLibraryFolder.state(of: folder, status: status, granted: [documents]) == .granted(through: documents))
        #expect(OpenSCADLibraryFolder.state(of: folder, status: status, granted: [folder]) == .granted(through: folder))
    }
}
