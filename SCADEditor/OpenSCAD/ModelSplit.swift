import SwiftUI

/// The editor with the model view beside or below it (`SplitLayout`), a
/// divider between that drags to share the space out; the editor alone
/// while there is no model. The editor keeps its view through every change
/// of axis, and the share survives one.
struct ModelSplit<Editor: View, Model: View>: View {

    let axis: Axis
    let editor: Editor
    let model: Model?

    /// The editor's share of the room the divider leaves.
    @State private var fraction = SplitLayout.standardFraction
    /// The share when the current drag began.
    @State private var dragStart: Double?
    /// The split's length along `axis`, to turn a drag's points into a share.
    @State private var length: CGFloat = 0

    init(axis: Axis, model: Model?, @ViewBuilder editor: () -> Editor) {
        self.axis = axis
        self.model = model
        self.editor = editor()
    }

    var body: some View {
        SplitLayout(axis: axis, fraction: fraction) {
            editor
            if let model {
                SplitDivider(axis: axis, onDrag: drag)
                model
            }
        }
        .onGeometryChange(for: CGSize.self) { $0.size } action: { size in
            length = axis == .horizontal ? size.width : size.height
        }
        .onChange(of: axis) { _, _ in dragStart = nil }
    }

    private func drag(by translation: CGFloat, ended: Bool) {
        let start = dragStart ?? fraction
        dragStart = ended ? nil : start
        guard length > 0 else { return }
        fraction = min(max(start + Double(translation / length), 0), 1)
    }
}

#Preview("Beside") {
    ModelSplit(axis: .horizontal, model: Rectangle().fill(.tertiary)) {
        Rectangle().fill(.quaternary)
    }
    .frame(width: 600, height: 300)
}

#Preview("Below") {
    ModelSplit(axis: .vertical, model: Rectangle().fill(.tertiary)) {
        Rectangle().fill(.quaternary)
    }
    .frame(width: 600, height: 400)
}

#Preview("No model yet") {
    ModelSplit(axis: .horizontal, model: Optional<Rectangle>.none) {
        Rectangle().fill(.quaternary)
    }
    .frame(width: 600, height: 300)
}
