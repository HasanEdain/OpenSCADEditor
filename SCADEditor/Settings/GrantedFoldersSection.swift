import SwiftUI

/// The folders SCADEditor may read, for the files models use and include,
/// each with a button to remove it.
struct GrantedFoldersSection: View {

    @Environment(LibraryAccess.self) private var access

    var body: some View {
        Section("Folders SCADEditor can read") {
            if access.grantedFolders.isEmpty {
                Text("None yet. A model that uses or includes a file SCADEditor can't read offers Grant access… on that line.")
                    .foregroundStyle(.secondary)
                    .textSelection(.enabled)
            }
            if !access.grantedFolders.isEmpty {
                Text("Removing a folder makes SCADEditor forget it. macOS may still let SCADEditor read a folder you once chose, at least until you quit.")
                    .font(.footnote)
                    .foregroundStyle(.secondary)
                    .textSelection(.enabled)
            }
            ForEach(access.grantedFolders, id: \.self) { folder in
                LabeledContent {
                    Button("Remove") { access.revoke(folder) }
                } label: {
                    Label(folder.lastPathComponent, systemImage: "folder")
                        .help(folder.path(percentEncoded: false))
                }
            }
        }
    }
}

#Preview("None granted") {
    Form { GrantedFoldersSection() }
        .formStyle(.grouped)
        .environment(LibraryAccess(store: GrantedFolderStore(defaults: UserDefaults(suiteName: "preview.none") ?? .standard)))
}
