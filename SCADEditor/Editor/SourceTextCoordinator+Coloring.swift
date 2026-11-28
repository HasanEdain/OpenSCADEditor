import AppKit

/// Syntax coloring: the live tokens' styles (`SyntaxTheme`) as display
/// attributes in the text storage, on the lines in view only, and the
/// bracket pair at the caret. A line is colored once per update of the
/// tokens (an edit, a comment opened, an analysis landing) or of the style;
/// scrolling colors only the lines newly in view. Attributes change neither
/// the text nor the undo history (`ENGINEERING_LOCAL.md`).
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

    /// Colors the lines in view not yet colored for these tokens and this
    /// style, if the tokens are of the text shown (no edit since they were
    /// found to match); otherwise newer ones are coming and the old colors
    /// stay. Then moves the bracket pair's highlight to the caret.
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
        let key = ColoringKey(generation: shownTokensGeneration, editCount: editCount, style: appliedStyle)
        if key != coloredKey {
            coloredKey = key
            coloredOffsets = IndexSet()
        }
        let text = storage.string as NSString
        let end = min(visible.upperBound, text.length)
        guard visible.lowerBound < end else { return }
        // Whole lines, so a line is never half colored.
        let lines = text.lineRange(for: NSRange(location: visible.lowerBound, length: end - visible.lowerBound))
        var uncolored = IndexSet(integersIn: lines.location ..< NSMaxRange(lines))
        uncolored.subtract(coloredOffsets)
        // Each style's attributes once: the style's fonts come from the font manager.
        let editor = appliedStyle ?? .standard
        let plain = SyntaxTheme.attributes(for: nil, in: editor)
        let styled = Dictionary(uniqueKeysWithValues: HighlightStyle.allCases.map { ($0, SyntaxTheme.attributes(for: $0, in: editor)) })
        storage.beginEditing()
        for stretch in uncolored.rangeView {
            color(NSRange(location: stretch.lowerBound, length: stretch.count), in: storage, tokens: tokens,
                  plain: plain, styled: styled)
        }
        coloredOffsets.formUnion(uncolored)
        highlightPair(in: storage, tokens: tokens, textView: textView)
        storage.endEditing()
    }

    /// Colors `range` (UTF-16, whole lines) from `tokens`, with `plain` for
    /// unstyled text and `styled` for each style.
    private func color(_ range: NSRange, in storage: NSTextStorage, tokens: LiveTokens,
                       plain: [NSAttributedString.Key: Any], styled: [HighlightStyle: [NSAttributedString.Key: Any]]) {
        guard let bytes = tokens.source.range(utf16: range) else { return }
        let length = (storage.string as NSString).length
        storage.removeAttribute(.underlineStyle, range: range)
        storage.removeAttribute(.backgroundColor, range: range)
        storage.addAttributes(plain, range: range)
        let overlapping = tokens.tokens(overlapping: bytes.start.utf8 ..< bytes.end.utf8)
        for index in overlapping.indices {
            guard let style = tokens.style(at: index),
                  let span = tokens.source.utf16Range(of: tokens.tokens[index].range) else { continue }
            // A token running in from an earlier line is colored only here.
            let shown = NSIntersectionRange(NSIntersectionRange(span, range), NSRange(location: 0, length: length))
            guard shown.length > 0 else { continue }
            storage.addAttributes(styled[style] ?? plain, range: shown)
        }
    }

    /// The bracket at the caret and its partner, from the analysis's pairs
    /// while the text is the one it analysed; the previous pair's highlight
    /// is taken away first.
    private func highlightPair(in storage: NSTextStorage, tokens: LiveTokens, textView: NSTextView) {
        let length = (storage.string as NSString).length
        for range in highlightedPair where NSMaxRange(range) <= length {
            storage.removeAttribute(.backgroundColor, range: range)
        }
        highlightedPair = []
        let caret = textView.selectedRange()
        guard caret.length == 0, let pairs = tokens.pairs, let offset = tokens.source.offset(utf16: caret.location),
              let (here, other) = pairs.pair(atCaret: offset, in: tokens.source) else { return }
        for range in [here, other] {
            guard let shown = tokens.source.utf16Range(of: range) else { continue }
            storage.addAttribute(.backgroundColor, value: SyntaxTheme.bracketPairBackground, range: shown)
            highlightedPair.append(shown)
        }
    }
}
