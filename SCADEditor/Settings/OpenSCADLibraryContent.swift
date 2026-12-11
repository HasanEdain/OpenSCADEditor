import SwiftUI

/// OpenSCAD's own library folder: whether SCADEditor may read it, with
/// Grant Access… until a granted folder holds it. Nothing when it doesn't
/// exist.
struct OpenSCADLibraryContent: View {

    let state: OpenSCADLibraryFolder.State
    let grant: () -> Void

    var body: some View {
        switch state {
        case .absent:
            EmptyView()
        case .notGranted:
            LabeledContent("~/\(OpenSCADLibraryFolder.pathFromHome)") {
                Button("Grant Access…", action: grant)
            }
            note("Where OpenSCAD keeps libraries such as BOSL2. SCADEditor can read the libraries your models use once you grant it.")
        case .granted(let folder):
            LabeledContent("~/\(OpenSCADLibraryFolder.pathFromHome)") {
                Text("Granted").foregroundStyle(.secondary)
            }
            note("Read through \(HomeRelativePath.text(for: folder)).")
        }
    }

    private func note(_ text: String) -> some View {
        Text(text)
            .font(.footnote)
            .foregroundStyle(.secondary)
            .textSelection(.enabled)
    }
}

#Preview("Not granted") {
    Form { Section("OpenSCAD’s library folder") { OpenSCADLibraryContent(state: .notGranted, grant: {}) } }
        .formStyle(.grouped)
}

#Preview("Granted") {
    Form {
        Section("OpenSCAD’s library folder") {
            OpenSCADLibraryContent(state: .granted(through: URL(filePath: "/Users/me/Documents/")), grant: {})
        }
    }
    .formStyle(.grouped)
}

#Preview("Absent") {
    Form { Section("OpenSCAD’s library folder") { OpenSCADLibraryContent(state: .absent, grant: {}) } }
        .formStyle(.grouped)
}
