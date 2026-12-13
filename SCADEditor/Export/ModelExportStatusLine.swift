import SwiftUI

/// Under the editor, once Export STL has run: that it is running, with
/// Stop, or how it ended, a failure in OpenSCAD's own words, selectable to
/// copy, until it is dismissed.
struct ModelExportStatusLine: View {

    let outcome: ModelExportOutcome?
    let isRunning: Bool
    var stop: () -> Void = {}
    var dismiss: () -> Void = {}

    var body: some View {
        HStack(spacing: Self.spacing) {
            if isRunning {
                ProgressView().controlSize(.small)
                Text("Exporting STL…")
                Button("Stop", action: stop)
                    .buttonStyle(.link)
            } else if let outcome {
                Image(systemName: outcome.isFailure ? "exclamationmark.triangle" : "square.and.arrow.up")
                    .foregroundStyle(outcome.isFailure ? .orange : .secondary)
                Text(outcome.summary)
                    .lineLimit(Self.lineLimit)
                    .textSelection(.enabled)
            }
            Spacer()
            if !isRunning {
                Button("Dismiss", systemImage: "xmark", action: dismiss)
                    .labelStyle(.iconOnly)
                    .buttonStyle(.borderless)
                    .help("Hide this line")
            }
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

#Preview("Running") {
    ModelExportStatusLine(outcome: nil, isRunning: true)
}

#Preview("Exported") {
    ModelExportStatusLine(outcome: .exported(fileName: "box.stl", duration: .milliseconds(1_240)), isRunning: false)
}

#Preview("Failed") {
    ModelExportStatusLine(outcome: .failed(reason: "ERROR: Parser error in file \"box.scad\", line 3: syntax error"),
                          isRunning: false)
}

#Preview("Wrote nothing") {
    ModelExportStatusLine(outcome: .failed(reason: "OpenSCAD wrote nothing"), isRunning: false)
}

#Preview("Stopped") {
    ModelExportStatusLine(outcome: .stopped, isRunning: false)
}
