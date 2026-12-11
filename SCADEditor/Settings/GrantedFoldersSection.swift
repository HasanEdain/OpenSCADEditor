import SwiftUI

/// The folders SCADEditor may read, for the files models use and include:
/// each with Remove, and Add Folder… for the folder projects live in.
struct GrantedFoldersSection: View {

    @Environment(LibraryAccess.self) private var access

    var body: some View {
        Section("Folders SCADEditor can read") {
            GrantedFoldersContent(folders: access.grantedFolders,
                                  add: { FolderGrantPanel.addFolder(through: access) },
                                  remove: { access.revoke($0) })
        }
    }
}

#Preview("None granted") {
    Form { GrantedFoldersSection() }
        .formStyle(.grouped)
        .environment(LibraryAccess(store: GrantedFolderStore(defaults: UserDefaults(suiteName: "preview.none") ?? .standard)))
}
