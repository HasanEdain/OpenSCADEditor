import MeshViewKit
import SwiftUI

/// Under the editor, once a render has run: how it ended, or that one is
/// running. A failure carries OpenSCAD's own message, selectable to copy.
/// A render's model, once drawn, adds how long after OpenSCAD it took to
/// reach the screen. OpenSCAD's messages with no line are counted after it
/// ("2 warnings"), and listed when the count is clicked. A render that
/// needed an experimental feature SCADEditor couldn't read says where to
/// grant it.
struct RenderStatusLine: View {

    let outcome: RenderOutcome?
    let isRunning: Bool
    var shownAfter: Duration?
    var messages: RenderMessages = .none
    /// The render needed an experimental feature, and OpenSCAD's
    /// preferences weren't read.
    var featuresNotRead = false
    @State private var showsMessages = false

    var body: some View {
        HStack(spacing: Self.spacing) {
            if isRunning {
                ProgressView().controlSize(.small)
                Text("Rendering…")
            } else if let outcome {
                Image(systemName: outcome.isFailure ? "exclamationmark.triangle" : "cube")
                    .foregroundStyle(outcome.isFailure ? .orange : .secondary)
                Text(text(for: outcome))
                    .lineLimit(Self.lineLimit)
                    .textSelection(.enabled)
                if outcome != .stopped, let count = messages.unlinedSummary {
                    messagesButton(count)
                }
                if featuresNotRead {
                    Text(Self.featuresNotReadText)
                        .foregroundStyle(.secondary)
                        .textSelection(.enabled)
                }
            }
            Spacer()
        }
        .font(.callout)
        .padding(.horizontal)
        .padding(.vertical, Self.verticalPadding)
        .background(.bar)
    }

    /// The count of messages with no line, listing them when clicked.
    private func messagesButton(_ count: String) -> some View {
        Button(count) { showsMessages = true }
            .buttonStyle(.link)
            .popover(isPresented: $showsMessages) {
                LineMarkerList(markers: messages.unlined.map {
                    LineMarker(location: 0, kind: LineMarker.Kind($0.severity), message: $0.text, stage: .render, count: $0.count)
                })
            }
    }

    private func text(for outcome: RenderOutcome) -> String {
        guard let shownAfter else { return outcome.summary }
        return "\(outcome.summary) · shown \(RenderOutcome.seconds(shownAfter)) later"
    }

    static let featuresNotReadText = "· needs an experimental feature; let SCADEditor read OpenSCAD’s preferences in Settings › Editor"

    private static let spacing: CGFloat = 6
    private static let verticalPadding: CGFloat = 4
    private static let lineLimit = 3
}

#Preview("Rendered") {
    RenderStatusLine(outcome: .rendered(mesh: MeshV1(), duration: .milliseconds(1464)), isRunning: false)
}

#Preview("Rendered and shown") {
    RenderStatusLine(outcome: .rendered(mesh: MeshV1(), duration: .milliseconds(300)), isRunning: false,
                     shownAfter: .milliseconds(1_140))
}

#Preview("Rendered, with messages of no line") {
    RenderStatusLine(outcome: .rendered(mesh: MeshV1(), duration: .milliseconds(1_210)), isRunning: false,
                     messages: RenderMessages(lined: [], unlined: [
                        RenderMessages.Message(severity: .warning, text: "PolySet -> Manifold conversion failed: NotManifold", line: nil),
                        RenderMessages.Message(severity: .error, text: "[manifold] Input mesh is not closed!", line: nil),
                     ]))
}

#Preview("Needed a feature not read") {
    RenderStatusLine(outcome: .empty(duration: .milliseconds(240)), isRunning: false, featuresNotRead: true)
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
