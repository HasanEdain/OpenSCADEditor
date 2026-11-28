import AppKit

/// One line in view, as the gutter draws it: where its text starts (UTF-16)
/// and the band it takes in the gutter, all of its wrapped rows; `lineHeight`
/// is its first row's, where a per-line control sits, and `baseline` where
/// that row's text sits, in the gutter's coordinates.
struct GutterRow: Equatable {
    let location: Int
    let frame: NSRect
    let lineHeight: CGFloat
    let baseline: CGFloat
}
