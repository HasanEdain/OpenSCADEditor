import SwiftUI

/// Why Export Variants… has no sets to show, and what to do about it: open
/// a set file, or grant the folder holding the one it couldn't read.
struct BatchSetFileStatus: View {

    /// The reading that found no sets, `nil` when no set file is known yet (an unsaved model).
    let reading: ParameterSetReading?
    let open: () -> Void
    let grantAccess: (UnreadFile) -> Void

    private static let spacing: CGFloat = 8

    var body: some View {
        VStack(alignment: .leading, spacing: Self.spacing) {
            Text(message)
                .textSelection(.enabled)
                .fixedSize(horizontal: false, vertical: true)
            HStack {
                if case .needsAccess(let unread) = reading {
                    Button("Grant Access…") { grantAccess(unread) }
                }
                Button("Open Set File…", action: open)
            }
        }
    }

    private var message: String {
        switch reading {
        case nil:
            "Open the parameter-set file to export, or save the model so the one OpenSCAD’s customizer keeps beside it is found."
        case .missing(let file):
            "There’s no set file “\(file.lastPathComponent)” beside the model. OpenSCAD’s customizer saves one there when you save a preset."
        case .needsAccess(let unread):
            "SCADEditor needs access to the folder holding “\(unread.file.lastPathComponent)” to read its sets."
        case .failed(let file, let reason):
            "“\(file.lastPathComponent)” couldn’t be read: \(reason)"
        case .refused(let file, let error):
            "“\(file.lastPathComponent)” can’t be exported: \(error.message)."
        case .read:
            ""
        }
    }
}

#Preview("No set file known") {
    BatchSetFileStatus(reading: nil, open: {}, grantAccess: { _ in }).padding().frame(width: 420)
}

#Preview("Missing") {
    BatchSetFileStatus(reading: .missing(URL(filePath: "/p/box.json")), open: {}, grantAccess: { _ in })
        .padding().frame(width: 420)
}

#Preview("Needs access") {
    BatchSetFileStatus(reading: .needsAccess(UnreadFile(file: URL(filePath: "/p/box.json"), folder: URL(filePath: "/p/"))),
                       open: {}, grantAccess: { _ in })
        .padding().frame(width: 420)
}

#Preview("Failed") {
    BatchSetFileStatus(reading: .failed(file: URL(filePath: "/p/box.json"), reason: "The file is locked."),
                       open: {}, grantAccess: { _ in })
        .padding().frame(width: 420)
}

#Preview("Refused") {
    BatchSetFileStatus(reading: .refused(file: URL(filePath: "/p/box.json"), .notJSON("unexpected '}' at byte 39; expected a key in quotes")),
                       open: {}, grantAccess: { _ in })
        .padding().frame(width: 420)
}
