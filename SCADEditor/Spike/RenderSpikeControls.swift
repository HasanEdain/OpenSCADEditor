#if DEBUG
import SwiftUI

/// The render spike's buttons and its report, given the state to show and
/// the actions to run. Holds no state of its own.
struct RenderSpikeControls: View {
    let lines: [String]
    let openSCADPath: String?
    let isBusy: Bool
    let locate: () -> Void
    let renderFile: () -> Void
    let renderFolder: () -> Void

    var body: some View {
        VStack(alignment: .leading, spacing: 12) {
            HStack {
                Button("Locate OpenSCAD…", action: locate)
                Button("Render a File…", action: renderFile)
                    .disabled(openSCADPath == nil)
                Button("Render a Folder…", action: renderFolder)
                    .disabled(openSCADPath == nil)
                if isBusy { ProgressView().controlSize(.small) }
            }
            .disabled(isBusy)
            Text(openSCADPath.map { "OpenSCAD: \($0)" } ?? "OpenSCAD not located yet")
                .textSelection(.enabled)
            ScrollView {
                Text(lines.isEmpty ? "No results yet." : lines.joined(separator: "\n"))
                    .font(.body.monospaced())
                    .textSelection(.enabled)
                    .frame(maxWidth: .infinity, alignment: .leading)
            }
        }
        .padding()
        .frame(minWidth: 560, minHeight: 360)
    }
}

#Preview("Not located") {
    RenderSpikeControls(lines: [], openSCADPath: nil, isBusy: false,
                        locate: {}, renderFile: {}, renderFolder: {})
}

#Preview("Rendering") {
    RenderSpikeControls(
        lines: [
            "Executable present: true; quarantined: false",
            "--version: exit 0, version 2026.10.31, supported: true",
            "— Folder grant: UseInclude, 2 file(s)",
            "Include.scad [manifold]: exit 0, 0.104 s, STL written: true",
        ],
        openSCADPath: "/Applications/OpenSCAD.app", isBusy: true,
        locate: {}, renderFile: {}, renderFolder: {})
}

#Preview("Failure") {
    RenderSpikeControls(
        lines: [
            "— Single-file grant: Use.scad",
            "Use.scad [manifold]: exit 1, 0.051 s, STL written: false",
            "    WARNING: Can't open library 'Library/Library.scad'.",
        ],
        openSCADPath: "/Applications/OpenSCAD.app", isBusy: false,
        locate: {}, renderFile: {}, renderFolder: {})
}
#endif
