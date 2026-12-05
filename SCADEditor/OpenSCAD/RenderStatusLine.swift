import SwiftUI

/// Under the editor, once a render has run: how it ended, or that one is
/// running. A failure carries OpenSCAD's own message, selectable to copy.
struct RenderStatusLine: View {

    let outcome: RenderOutcome?
    let isRunning: Bool

    var body: some View {
        HStack(spacing: Self.spacing) {
            if isRunning {
                ProgressView().controlSize(.small)
                Text("Rendering…")
            } else if let outcome {
                Image(systemName: outcome.isFailure ? "exclamationmark.triangle" : "cube")
                    .foregroundStyle(outcome.isFailure ? .orange : .secondary)
                Text(outcome.summary)
                    .lineLimit(Self.lineLimit)
                    .textSelection(.enabled)
            }
            Spacer()
        }
        .font(.callout)
        .padding(.horizontal)
        .padding(.vertical, Self.verticalPadding)
        .background(.bar)
    }

    private static let spacing: CGFloat = 6
    private static let verticalPadding: CGFloat = 4
    private static let lineLimit = 3
}

#Preview("Rendered") {
    RenderStatusLine(outcome: .rendered(mesh: URL(filePath: "/tmp/model.stl"), duration: .milliseconds(1464)), isRunning: false)
}

#Preview("Running") {
    RenderStatusLine(outcome: nil, isRunning: true)
}

#Preview("Failed") {
    RenderStatusLine(outcome: .failed(reason: "ERROR: Parser error in file \"Box.scad\", line 3: syntax error"), isRunning: false)
}

#Preview("Empty") {
    RenderStatusLine(outcome: .empty(duration: .milliseconds(80)), isRunning: false)
}

#Preview("Stopped") {
    RenderStatusLine(outcome: .stopped, isRunning: false)
}
