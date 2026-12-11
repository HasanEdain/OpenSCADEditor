import SwiftUI

/// One granted folder: its path from the home folder, truncated in the
/// middle when long, the full path on hover, with Remove.
struct GrantedFolderRow: View {

    let folder: URL
    var home: URL = RealHome.url
    let remove: () -> Void

    var body: some View {
        LabeledContent {
            Button("Remove", action: remove)
        } label: {
            Label {
                Text(HomeRelativePath.text(for: folder, home: home))
                    .lineLimit(1)
                    .truncationMode(.middle)
            } icon: {
                Image(systemName: "folder")
            }
            .help(folder.path(percentEncoded: false))
        }
    }
}

#Preview("Inside home") {
    Form {
        GrantedFolderRow(folder: URL(filePath: "/Users/me/Documents/HasanCreates/3DFDM/ForSale/Wholesale/1_144/Furniture/lib/"),
                         home: URL(filePath: "/Users/me/"), remove: {})
    }
    .formStyle(.grouped)
    .frame(width: 420)
}

#Preview("Outside home") {
    Form {
        GrantedFolderRow(folder: URL(filePath: "/Volumes/Projects/OpenSCAD/"), home: URL(filePath: "/Users/me/"), remove: {})
    }
    .formStyle(.grouped)
}
