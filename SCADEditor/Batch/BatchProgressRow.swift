import SwiftUI

/// One file of a batch: its name, where it is, and a failure's reason.
struct BatchProgressRow: View {

    let fileName: String
    let state: BatchFileState

    /// Between the file's line and a failure's reason.
    private static let spacing: CGFloat = 2

    var body: some View {
        VStack(alignment: .leading, spacing: Self.spacing) {
            HStack {
                icon
                Text(fileName).textSelection(.enabled)
                Spacer()
                Text(status).foregroundStyle(.secondary)
            }
            if case .finished(.failed(let reason)) = state {
                Text(reason)
                    .font(.callout)
                    .foregroundStyle(.red)
                    .textSelection(.enabled)
                    .fixedSize(horizontal: false, vertical: true)
            }
        }
    }

    @ViewBuilder private var icon: some View {
        switch state {
        case .waiting: Image(systemName: "circle").foregroundStyle(.secondary)
        case .rendering: ProgressView().controlSize(.small)
        case .finished(.written): Image(systemName: "checkmark.circle.fill").foregroundStyle(.green)
        case .finished(.failed): Image(systemName: "xmark.octagon.fill").foregroundStyle(.red)
        case .finished(.stopped): Image(systemName: "stop.circle").foregroundStyle(.secondary)
        }
    }

    private var status: String {
        switch state {
        case .waiting: "Waiting"
        case .rendering: "Rendering"
        case .finished(.written): "Written"
        case .finished(.failed): "Failed"
        case .finished(.stopped): "Stopped"
        }
    }

    static let previewFiles = [
        BatchFile(setName: "small", format: .stl, fileName: "small.stl"),
        BatchFile(setName: "1/8in", format: .stl, fileName: "1-8in.stl"),
        BatchFile(setName: "Grande café", format: .stl, fileName: "Grande café.stl"),
        BatchFile(setName: "big", format: .stl, fileName: "big.stl"),
    ]
}

#Preview("Every state") {
    VStack(alignment: .leading) {
        BatchProgressRow(fileName: "small.stl", state: .waiting)
        BatchProgressRow(fileName: "small.stl", state: .rendering)
        BatchProgressRow(fileName: "small.stl", state: .finished(.written))
        BatchProgressRow(fileName: "big.stl", state: .finished(.failed(reason: "ERROR: Assertion '(size < 3)' failed in file box.scad, line 2")))
        BatchProgressRow(fileName: "small.stl", state: .finished(.stopped))
    }
    .padding().frame(width: 420)
}
