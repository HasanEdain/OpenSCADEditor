import SwiftUI

/// What Render shows when OpenSCAD can't render: why it's needed or what's
/// wrong with the one chosen, and what to do: choose it, download it, or try
/// again. Once one is chosen and ready, Render goes on (`RenderControls`).
struct OpenSCADSheet: View {

    let status: OpenSCADStatus
    let choose: () -> Void
    let tryAgain: () -> Void
    let dismiss: () -> Void

    private static let width: CGFloat = 420
    private static let spacing: CGFloat = 16

    var body: some View {
        VStack(alignment: .leading, spacing: Self.spacing) {
            Label(title, systemImage: status.isReady ? "checkmark.circle" : "cube")
                .font(.headline)
            Text(status.message)
                .textSelection(.enabled)
                .fixedSize(horizontal: false, vertical: true)
            // A quarantined copy is downloaded already: no link.
            if !status.isReady, status != .quarantined, let page = URL(string: OpenSCADStatus.downloadPage) {
                Link("Download OpenSCAD \(OpenSCADVersion.required)", destination: page)
            }
            HStack {
                Spacer()
                if status == .quarantined { Button("Try Again", action: tryAgain) }
                Button(status == .notChosen ? "Choose OpenSCAD…" : "Choose Another…", action: choose)
                Button(status.isReady ? "Done" : "Cancel", action: dismiss)
                    .keyboardShortcut(status.isReady ? .defaultAction : .cancelAction)
            }
        }
        .padding()
        .frame(width: Self.width)
    }

    private var title: String {
        status.isReady ? "OpenSCAD is ready" : "Rendering needs OpenSCAD"
    }
}

#Preview("Not chosen yet") {
    OpenSCADSheet(status: .notChosen, choose: {}, tryAgain: {}, dismiss: {})
}

#Preview("Ready") {
    OpenSCADSheet(status: .ready(version: OpenSCADVersion.required), choose: {}, tryAgain: {}, dismiss: {})
}

#Preview("Another version") {
    OpenSCADSheet(status: .wrongVersion(found: "2021.01.01"), choose: {}, tryAgain: {}, dismiss: {})
}

#Preview("Quarantined") {
    OpenSCADSheet(status: .quarantined, choose: {}, tryAgain: {}, dismiss: {})
}

#Preview("Not OpenSCAD") {
    OpenSCADSheet(status: .notOpenSCAD, choose: {}, tryAgain: {}, dismiss: {})
}

#Preview("Won't run") {
    OpenSCADSheet(status: .wontRun, choose: {}, tryAgain: {}, dismiss: {})
}
