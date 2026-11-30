import AppKit

/// What the colored lines were colored for: the live tokens' update, the
/// text's edit count, the style, the theme, the column guide's column and dimming, and the tab
/// width, which moves where the dimming starts on a tab-indented line.
/// While it holds, a line colored once isn't colored again.
struct ColoringKey: Equatable {
    let generation: Int
    let editCount: Int
    let style: EditorStyle?
    let theme: SyntaxTheme
    let guideColumn: Int
    let guideDim: Double
    let tabWidth: Int
}
