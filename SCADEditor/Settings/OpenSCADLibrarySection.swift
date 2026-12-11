import SwiftUI

/// OpenSCAD's own library folder, offered for a grant when it exists
/// (`OpenSCADLibraryFolder`); hidden when it doesn't.
struct OpenSCADLibrarySection: View {

    @Environment(LibraryAccess.self) private var access

    var body: some View {
        let folder = OpenSCADLibraryFolder.url()
        let state = OpenSCADLibraryFolder.state(of: folder, status: FileStatus.of(folder), granted: access.grantedFolders)
        if state != .absent {
            Section("OpenSCAD’s library folder") {
                OpenSCADLibraryContent(state: state) {
                    FolderGrantPanel.ask(forLibraryFolder: folder, through: access)
                }
            }
        }
    }
}

#Preview {
    Form { OpenSCADLibrarySection() }
        .formStyle(.grouped)
        .environment(LibraryAccess(store: GrantedFolderStore(defaults: UserDefaults(suiteName: "preview.library") ?? .standard)))
}
