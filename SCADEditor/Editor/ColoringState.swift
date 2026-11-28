import Foundation

/// What the view was colored for: the offsets in view, the live tokens'
/// update, the text's edit count and the caret (its bracket pair). Coloring
/// again for the same is skipped.
struct ColoringState: Equatable {
    let visible: Range<Int>
    let generation: Int
    let editCount: Int
    let caret: NSRange
}
