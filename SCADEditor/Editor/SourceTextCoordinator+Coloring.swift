import AppKit

/// Syntax coloring: the live tokens' styles (`SyntaxTheme`) as display
/// attributes in the text storage, on the lines in view and a screen above
/// and below (`ColoringReach`), and the bracket pair at the caret, with the
/// letters past the column guide dimmed. A line is colored once per update
/// of the tokens (an edit, a comment opened, an analysis landing), of the
/// style, of the theme, or of the guide; scrolling colors only the lines
/// newly in reach. Attributes change neither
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
        // The spans that fold come from these tokens.
        gutter?.needsDisplay = true
        completionTokensChanged()
    }

    /// Colors the lines in reach not yet colored for these tokens and this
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
        let key = ColoringKey(generation: shownTokensGeneration, editCount: editCount, style: appliedStyle,
                              theme: theme, guideColumn: guideColumn, guideDim: guideDim, tabWidth: tabWidth)
        if key != coloredKey {
            coloredKey = key
            coloredOffsets = IndexSet()
        }
        let text = storage.string as NSString
        guard visible.lowerBound < min(visible.upperBound, text.length) else { return }
        // Whole lines, so a line is never half colored, a screen ahead each way.
        let lines = ColoringReach.lines(around: visible, in: text)
        var uncolored = IndexSet(integersIn: lines.location ..< NSMaxRange(lines))
        uncolored.subtract(coloredOffsets)
        storage.beginEditing()
        for stretch in uncolored.rangeView {
            color(NSRange(location: stretch.lowerBound, length: stretch.count), in: storage, tokens: tokens)
        }
        coloredOffsets.formUnion(uncolored)
        highlightPair(in: storage, tokens: tokens, textView: textView)
        storage.endEditing()
    }

    /// Colors `range` (UTF-16, whole lines) from `tokens`.
    private func color(_ range: NSRange, in storage: NSTextStorage, tokens: LiveTokens) {
        guard let bytes = tokens.source.range(utf16: range) else { return }
        let font = appliedStyle?.font ?? EditorStyle.standard.font
        let textColor = appliedStyle?.textColor ?? .textColor
        let length = (storage.string as NSString).length
        storage.removeAttribute(.underlineStyle, range: range)
        storage.removeAttribute(.backgroundColor, range: range)
        storage.addAttributes(theme.attributes(for: nil, font: font, textColor: textColor), range: range)
        let overlapping = tokens.tokens(overlapping: bytes.start.utf8 ..< bytes.end.utf8)
        for index in overlapping.indices {
            guard let style = tokens.style(at: index),
                  let span = tokens.source.utf16Range(of: tokens.tokens[index].range) else { continue }
            // A token running in from an earlier line is colored only here.
            let shown = NSIntersectionRange(NSIntersectionRange(span, range), NSRange(location: 0, length: length))
            guard shown.length > 0 else { continue }
            storage.addAttributes(theme.attributes(for: style, font: font, textColor: textColor), range: shown)
        }
        dimPastGuide(range, in: storage, textColor: textColor)
    }

    /// Lowers the opacity of the letters in `range` past the column guide,
    /// keeping each one's color, so the background stays untouched
    /// (`column-guide-tuning`). At full strength nothing changes.
    private func dimPastGuide(_ range: NSRange, in storage: NSTextStorage, textColor: NSColor) {
        guard guideDim < ColumnGuide.dims.upperBound else { return }
        let text = storage.string as NSString
        for past in ColumnGuide.pastGuide(in: text, lines: range, column: guideColumn, tabWidth: tabWidth) {
            storage.enumerateAttribute(.foregroundColor, in: past) { value, run, _ in
                let color = (value as? NSColor) ?? textColor
                storage.addAttribute(.foregroundColor, value: color.withAlphaComponent(guideDim), range: run)
            }
        }
    }

    /// The analysis's pairs while the text is the one it analysed; while
    /// typing, the live tokens' brackets counted, once per update.
    private func pairs(of tokens: LiveTokens) -> BracketPairs? {
        if let analysed = tokens.pairs { return analysed }
        if let counted = countedPairs, counted.generation == shownTokensGeneration { return counted.pairs }
        let counted = BracketPairs(counting: tokens.tokens)
        countedPairs = (shownTokensGeneration, counted)
        return counted
    }

    /// The bracket at the caret and its partner, from the analysis's pairs
    /// while the text is the one it analysed, else the live tokens'; the
    /// previous pair's highlight is taken away first.
    private func highlightPair(in storage: NSTextStorage, tokens: LiveTokens, textView: NSTextView) {
        let length = (storage.string as NSString).length
        for range in highlightedPair where NSMaxRange(range) <= length {
            storage.removeAttribute(.backgroundColor, range: range)
        }
        highlightedPair = []
        let caret = textView.selectedRange()
        guard caret.length == 0, let pairs = pairs(of: tokens), let offset = tokens.source.offset(utf16: caret.location),
              let (here, other) = pairs.pair(atCaret: offset, in: tokens.source) else { return }
        for range in [here, other] {
            guard let shown = tokens.source.utf16Range(of: range) else { continue }
            storage.addAttribute(.backgroundColor, value: theme.bracketPairBackground, range: shown)
            highlightedPair.append(shown)
        }
    }
}
