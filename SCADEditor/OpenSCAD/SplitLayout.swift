import SwiftUI

/// The editor and the model view side by side or one above the other, as
/// `axis` says, with a divider between: subviews are the editor, the
/// divider and the model, or the editor alone. One layout for both axes, so
/// switching between them keeps the editor's view (its scroll, selection
/// and folds) where `HSplitView` and `VSplitView` would rebuild it.
struct SplitLayout: Layout {

    let axis: Axis
    /// The editor's share of the length the divider leaves, 0…1.
    let fraction: Double

    /// The least either side is given along the axis, in points, while there is room.
    static let minimumLength: CGFloat = 200
    /// The editor's share until the divider is dragged.
    static let standardFraction = 0.6

    func sizeThatFits(proposal: ProposedViewSize, subviews: Subviews, cache: inout ()) -> CGSize {
        proposal.replacingUnspecifiedDimensions()
    }

    func placeSubviews(in bounds: CGRect, proposal: ProposedViewSize, subviews: Subviews, cache: inout ()) {
        guard subviews.count == 3 else {
            subviews.first?.place(at: bounds.origin, proposal: ProposedViewSize(bounds.size))
            return
        }
        let horizontal = axis == .horizontal
        let total = horizontal ? bounds.width : bounds.height
        let across = horizontal ? bounds.height : bounds.width
        let divider = subviews[1].sizeThatFits(.unspecified)
        let dividerLength = horizontal ? divider.width : divider.height
        let first = Self.firstLength(available: max(0, total - dividerLength), fraction: fraction, minimum: Self.minimumLength)
        let lengths = [first, dividerLength, max(0, total - dividerLength - first)]
        var offset: CGFloat = 0
        for (subview, length) in zip(subviews, lengths) {
            let origin = horizontal ? CGPoint(x: bounds.minX + offset, y: bounds.minY) : CGPoint(x: bounds.minX, y: bounds.minY + offset)
            let size = horizontal ? CGSize(width: length, height: across) : CGSize(width: across, height: length)
            subview.place(at: origin, proposal: ProposedViewSize(size))
            offset += length
        }
    }

    /// The editor's length: its share of `available`, kept to at least
    /// `minimum` on each side while there is room for both, and split evenly
    /// when there isn't. A share that isn't a number counts as half.
    static func firstLength(available: CGFloat, fraction: Double, minimum: CGFloat) -> CGFloat {
        guard available > 0 else { return 0 }
        let share = fraction.isFinite ? min(max(fraction, 0), 1) : 0.5
        guard available >= 2 * minimum else { return available / 2 }
        return min(max(available * share, minimum), available - minimum)
    }
}
