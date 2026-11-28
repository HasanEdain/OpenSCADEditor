import AppKit

/// What the colored lines were colored for: the live tokens' update, the
/// text's edit count and the style. While it holds, a line colored once
/// isn't colored again.
struct ColoringKey: Equatable {
    let generation: Int
    let editCount: Int
    let style: EditorStyle?
}
