import SwiftUI

/// The folder a batch writes into, and the button choosing it.
struct BatchFolderRow: View {

    let folder: URL?
    let choose: () -> Void

    var body: some View {
        HStack {
            Text("Save to").font(.headline)
            if let folder {
                Label(folder.lastPathComponent, systemImage: "folder")
                    .help(folder.path(percentEncoded: false))
            } else {
                Text("No folder chosen").foregroundStyle(.secondary)
            }
            Spacer()
            Button("Choose…", action: choose)
        }
    }
}

#Preview("Chosen") {
    BatchFolderRow(folder: URL(filePath: "/Users/u/Prints/Gears/"), choose: {}).padding().frame(width: 420)
}

#Preview("Not chosen") {
    BatchFolderRow(folder: nil, choose: {}).padding().frame(width: 420)
}
