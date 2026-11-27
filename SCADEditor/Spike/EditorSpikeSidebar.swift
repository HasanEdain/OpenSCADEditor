#if DEBUG
import SwiftUI

/// The editor spike's controls: open and scale up a file, the fold regions
/// to toggle, and the report.
struct EditorSpikeSidebar: View {

    let model: EditorSpikeModel

    var body: some View {
        VStack(alignment: .leading, spacing: 8) {
            HStack {
                Button("Open…") { model.open() }
                Button("Scale ×\(EditorSpikeModel.scaleFactor)") { model.scaleUp() }
                Button("Report edits") { model.reportEdits() }
            }
            Text("Fold regions").font(.headline)
            List(model.analysis.folds, id: \.openingLine) { region in
                Toggle("Line \(region.openingLine) (hides \(region.hiddenLines.count))", isOn: SwiftUI.Binding(
                    get: { model.folded.contains(region.openingLine) },
                    set: { _ in model.toggleFold(region) }))
            }
            Text("Report").font(.headline)
            ScrollView {
                Text(model.report.lines.joined(separator: "\n"))
                    .font(.caption.monospaced())
                    .textSelection(.enabled)
                    .frame(maxWidth: .infinity, alignment: .leading)
            }
        }
        .padding()
    }
}

#Preview {
    EditorSpikeSidebar(model: EditorSpikeModel())
        .frame(width: 280, height: 480)
}
#endif
