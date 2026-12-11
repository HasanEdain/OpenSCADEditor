import SwiftUI

/// The folders SCADEditor may read, each with Remove, and Add Folder… to
/// grant the folder the user's projects live in.
struct GrantedFoldersContent: View {

    let folders: [URL]
    var home: URL = RealHome.url
    let add: () -> Void
    let remove: (URL) -> Void

    var body: some View {
        if folders.isEmpty {
            Text("None yet. Add the folder your projects live in, so models can use and include any file in it. A model that reaches a file SCADEditor can’t read also offers Grant access… on that line.")
                .foregroundStyle(.secondary)
                .textSelection(.enabled)
        } else {
            Text("Removing a folder makes SCADEditor forget it. macOS may still let SCADEditor read a folder you once chose, at least until you quit.")
                .font(.footnote)
                .foregroundStyle(.secondary)
                .textSelection(.enabled)
        }
        ForEach(folders, id: \.self) { folder in
            GrantedFolderRow(folder: folder, home: home) { remove(folder) }
        }
        Button("Add Folder…", action: add)
    }
}

#Preview("None granted") {
    Form { Section("Folders SCADEditor can read") { GrantedFoldersContent(folders: [], add: {}, remove: { _ in }) } }
        .formStyle(.grouped)
}

#Preview("Several granted") {
    Form {
        Section("Folders SCADEditor can read") {
            GrantedFoldersContent(folders: [URL(filePath: "/Users/me/Documents/HasanCreates/3DFDM/ForSale/Wholesale/1_144/Furniture/"),
                                            URL(filePath: "/Users/me/Documents/OpenSCAD/libraries/"),
                                            URL(filePath: "/Volumes/Projects/")],
                                  home: URL(filePath: "/Users/me/"), add: {}, remove: { _ in })
        }
    }
    .formStyle(.grouped)
    .frame(width: 520)
}
