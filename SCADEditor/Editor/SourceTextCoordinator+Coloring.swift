import AppKit

/// Syntax coloring: the live tokens' styles (`SyntaxTheme`) as display
/// attributes in the text storage, on the lines in view only, set again as
/// lines scroll into view, and the bracket pair at the caret. Attributes
/// change neither the text nor the undo history (`ENGINEERING_LOCAL.md`).
extension SourceTextCoordinator {

    /// Colors with the tokens of a newer update.
    func show(_ tokens: LiveTokens?, generation: Int) {
        guard generation != shownTokensGeneration else { return }
        shownTokensGeneration = generation
        liveTokens = tokens
        // Are these tokens of what is shown? The document's text follows every
        // edit and the tokens were made from it, so this is usually the same
        // string (a pointer check), not a comparison of the bridged storage.
        let matches = tokens?.source.text == document.text
        tokensMatchEditCount = matches ? editCount : nil
        colorViewport()
    }

    /// Colors the lines in view from the live tokens, if they are of the
    /// text shown (no edit since they were found to match); otherwise newer
    /// ones are coming and the old colors stay.
    func colorViewport() {
        guard let textView, let storage = textView.textStorage, let tokens = liveTokens,
              let layout = textView.textLayoutManager, let content = layout.textContentManager,
              tokensMatchEditCount == editCount else { return }
        // Before the first layout there is no viewport yet; lay it out, as
        // placing markers does, rather than wait for a scroll.
        if layout.textViewportLayoutController.viewportRange == nil {
            layout.textViewportLayoutController.layoutViewport()
        }
        guard let visible = visibleOffsets(layout, content) else { return }
        let state = ColoringState(visible: visible, generation: shownTokensGeneration, editCount: editCount,
                                  caret: textView.selectedRange())
        guard state != coloredState else { return }
        coloredState = state
        let source = tokens.source
        let length = (storage.string as NSString).length
        let shown = NSRange(location: visible.lowerBound, length: min(visible.upperBound, length) - visible.lowerBound)
        guard shown.length > 0, let bytes = source.range(utf16: shown) else { return }
        let font = appliedStyle?.font ?? EditorStyle.standard.font
        let textColor = appliedStyle?.textColor ?? .textColor
        storage.beginEditing()
        storage.removeAttribute(.underlineStyle, range: shown)
        storage.removeAttribute(.backgroundColor, range: shown)
        storage.addAttributes(SyntaxTheme.attributes(for: nil, font: font, textColor: textColor), range: shown)
        let overlapping = tokens.tokens(overlapping: bytes.start.utf8 ..< bytes.end.utf8)
        for index in overlapping.indices {
            guard let style = tokens.style(at: index), let range = source.utf16Range(of: tokens.tokens[index].range)
            else { continue }
            storage.addAttributes(SyntaxTheme.attributes(for: style, font: font, textColor: textColor),
                                  range: NSIntersectionRange(range, NSRange(location: 0, length: length)))
        }
        highlightPair(in: storage, tokens: tokens, textView: textView)
        storage.endEditing()
    }

    /// The bracket at the caret and its partner, from the analysis's pairs
    /// while the text is the one it analysed.
    private func highlightPair(in storage: NSTextStorage, tokens: LiveTokens, textView: NSTextView) {
        let caret = textView.selectedRange()
        guard caret.length == 0, let pairs = tokens.pairs, let offset = tokens.source.offset(utf16: caret.location),
              let (here, other) = pairs.pair(atCaret: offset, in: tokens.source) else { return }
        for range in [here, other] {
            guard let shown = tokens.source.utf16Range(of: range) else { continue }
            storage.addAttribute(.backgroundColor, value: SyntaxTheme.bracketPairBackground, range: shown)
        }
    }
}
