import SwiftUI

/// The line between the editor and the model view: a hairline in the
/// separator color, with a wider band to grab, the resize pointer over it,
/// reporting each drag's movement along `axis` in points.
struct SplitDivider: View {

    let axis: Axis
    let onDrag: (_ translation: CGFloat, _ ended: Bool) -> Void

    /// The band that takes the pointer, wider than the line it draws.
    private static let grabThickness: CGFloat = 7
    private static let lineThickness: CGFloat = 1

    var body: some View {
        ZStack {
            Color.clear
            Rectangle()
                .fill(.separator)
                .frame(width: axis == .horizontal ? Self.lineThickness : nil,
                       height: axis == .vertical ? Self.lineThickness : nil)
        }
        .frame(width: axis == .horizontal ? Self.grabThickness : nil,
               height: axis == .vertical ? Self.grabThickness : nil)
        .contentShape(Rectangle())
        .pointerStyle(axis == .horizontal ? .columnResize : .rowResize)
        .gesture(
            DragGesture(minimumDistance: 1, coordinateSpace: .global)
                .onChanged { onDrag(axis == .horizontal ? $0.translation.width : $0.translation.height, false) }
                .onEnded { onDrag(axis == .horizontal ? $0.translation.width : $0.translation.height, true) }
        )
        .accessibilityHidden(true)
    }
}

#Preview("Beside") {
    HStack(spacing: 0) {
        Rectangle().fill(.quaternary)
        SplitDivider(axis: .horizontal) { _, _ in }
        Rectangle().fill(.tertiary)
    }
    .frame(width: 300, height: 120)
}

#Preview("Below") {
    VStack(spacing: 0) {
        Rectangle().fill(.quaternary)
        SplitDivider(axis: .vertical) { _, _ in }
        Rectangle().fill(.tertiary)
    }
    .frame(width: 300, height: 120)
}
