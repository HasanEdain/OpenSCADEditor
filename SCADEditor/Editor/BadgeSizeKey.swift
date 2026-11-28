import Foundation

/// What decides a badge's size: what it shows (each marker's kind and
/// message, its action's title, how many more it hides), its height, and
/// the width it wraps to, if it wraps.
struct BadgeSizeKey: Hashable {
    let shown: [String]
    let hidden: Int
    let height: CGFloat
    let wrapWidth: CGFloat?

    init(_ group: LineMarkerGroup, height: CGFloat, wrapWidth: CGFloat?) {
        let first = group.shown.map { ["\($0.kind)", $0.message, $0.action?.title ?? ""] } ?? []
        shown = first
        hidden = group.hiddenCount
        self.height = height
        self.wrapWidth = wrapWidth
    }
}
