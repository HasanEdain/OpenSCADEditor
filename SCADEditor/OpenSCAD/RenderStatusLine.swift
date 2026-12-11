import MeshViewKit
import SwiftUI

/// Under the editor, once a render has run: how it ended, or that one is
/// running. A failure carries OpenSCAD's own message, selectable to copy.
/// A render's model, once drawn, adds how long after OpenSCAD it took to
/// reach the screen. OpenSCAD's messages with no line are counted after it
/// ("2 warnings"), and listed when the count is clicked. A render that
/// needed an experimental feature SCADEditor couldn't read says where to
/// grant it; one that couldn't read a file offers **Grant access…** for
/// the first such file (another, if any, comes up once that one is read).
struct RenderStatusLine: View {

    let outcome: RenderOutcome?
    let isRunning: Bool
    var shownAfter: Duration?
    var messages: RenderMessages = .none
    /// The render needed an experimental feature, and OpenSCAD's
    /// preferences weren't read.
    var featuresNotRead = false
    /// The files the render couldn't read for want of a grant.
    var unreadFiles: [UnreadFile] = []
    /// Asks for the first of `unreadFiles`.
    var grantAccess: () -> Void = {}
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
                if let unread = unreadFiles.first { unreadNotice(unread, saysWhy: !outcome.isFailure) }
            }
            Spacer()
        }
        .font(.callout)
        .padding(.horizontal)
        .padding(.vertical, Self.verticalPadding)
        .background(.bar)
    }

    /// The button that asks for `unread`, after what it needs when the
    /// render didn't fail; a failure's reason, OpenSCAD's own, names it already.
    @ViewBuilder
    private func unreadNotice(_ unread: UnreadFile, saysWhy: Bool) -> some View {
        if saysWhy {
            let more = unreadFiles.count > 1 ? " (and \(unreadFiles.count - 1) more)" : ""
            Text("· \(unread.message)\(more)")
                .foregroundStyle(.secondary)
                .textSelection(.enabled)
        }
        Button("Grant access…", action: grantAccess)
            .buttonStyle(.link)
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

#Preview("Couldn't read a file") {
    RenderStatusLine(outcome: .failed(reason: "WARNING: Could not read file '/Users/me/Models/Kitchen/Kitchen.json' in file Kitchen.scad, line 9"),
                     isRunning: false,
                     unreadFiles: [UnreadFile(file: URL(filePath: "/Users/me/Models/Kitchen/Kitchen.json"),
                                              folder: URL(filePath: "/Users/me/Models/Kitchen/", directoryHint: .isDirectory))])
}

#Preview("Rendered without two files") {
    RenderStatusLine(outcome: .rendered(mesh: MeshV1(), duration: .milliseconds(410)), isRunning: false,
                     unreadFiles: [UnreadFile(file: URL(filePath: "/Users/me/Models/parts/handle.stl"),
                                              folder: URL(filePath: "/Users/me/Models/", directoryHint: .isDirectory)),
                                   UnreadFile(file: URL(filePath: "/Users/me/Models/parts/knob.stl"),
                                              folder: URL(filePath: "/Users/me/Models/", directoryHint: .isDirectory))])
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
