import AppKit

/// Folding (`Spikes/FoldGutter.md`): a fold hides its lines by skipping
/// their paragraphs, so the text, the storage and undo never change. The
/// spans that can fold come from the live tokens, while they are of the
/// text shown; triangles in the gutter (a folded span's always, an open
/// one's while the pointer is over it) and the View menu's commands fold
/// and unfold them, and a folded span shows a badge after its opening line.
extension SourceTextCoordinator: NSTextContentManagerDelegate {

    /// A triangle's height as a share of its line's.
    private static let triangleShare: CGFloat = 0.55

    nonisolated func textContentManager(_ textContentManager: NSTextContentManager, shouldEnumerate textElement: NSTextElement,
                                        options: NSTextContentManager.EnumerationOptions = []) -> Bool {
        MainActor.assumeIsolated {
            guard !foldState.isEmpty, let start = textElement.elementRange?.location else { return true }
            let offset = textContentManager.offset(from: textContentManager.documentRange.location, to: start)
            return !foldState.hides(lineStartingAt: offset)
        }
    }

    /// The spans that can fold, while the live tokens are of the text shown;
    /// none while they are a keystroke behind, when their offsets don't hold.
    var foldSpans: [FoldSpan] {
        guard let tokens = liveTokens, tokensMatchEditCount == editCount else { return [] }
        if let cached = foldSpansCache, cached.generation == shownTokensGeneration { return cached.spans }
        let pairs = tokens.pairs ?? BracketPairs(counting: tokens.tokens)
        let spans = FoldSpans.spans(tokens: tokens, pairs: pairs)
        foldSpansCache = (shownTokensGeneration, spans)
        return spans
    }

    func attachGutter() {
        guard let gutter else { return }
        gutter.drawRow = { [weak self] row in self?.drawTriangle(for: row) }
        gutter.clickRow = { [weak self] row in self?.toggleFold(atLine: row.location) }
        (textView as? SourceNSTextView)?.foldCommand = { [weak self] command in self?.perform(command) }
    }

    func perform(_ command: FoldCommand) {
        guard let textView else { return }
        let caret = textView.selectedRange().location
        // The innermost span on the caret's lines.
        let here = foldSpans.filter { $0.covers(caret) }.min { $0.end - $0.openingLineStart < $1.end - $1.openingLineStart }
        switch command {
        case .fold: if let here { fold(here) }
        case .unfold:
            let folded = foldSpans.filter { $0.covers(caret) && foldState.isFolded($0) }
            if let innermost = folded.min(by: { $0.end - $0.openingLineStart < $1.end - $1.openingLineStart }) {
                foldState.unfold(innermost)
                foldsChanged()
            }
        case .foldAll:
            for span in foldSpans { foldState.fold(span, lineCount: lineCount(of: span)) }
            moveCaretOutOfFolds()
            foldsChanged()
        case .unfoldAll:
            foldState.unfoldAll()
            foldsChanged()
        }
    }

    func toggleFold(atLine location: Int) {
        guard let span = foldSpans.first(where: { $0.openingLineStart == location }) else { return }
        if foldState.isFolded(span) {
            foldState.unfold(span)
            foldsChanged()
        } else {
            fold(span)
        }
    }

    func fold(_ span: FoldSpan) {
        foldState.fold(span, lineCount: lineCount(of: span))
        moveCaretOutOfFolds()
        foldsChanged()
    }

    /// Lays the text out again around the folds, and redraws the gutter and
    /// the badges.
    func foldsChanged() {
        guard let layout = textView?.textLayoutManager else { return }
        layout.invalidateLayout(for: layout.documentRange)
        layout.textViewportLayoutController.layoutViewport()
        gutter?.needsDisplay = true
        setMarkers(lineMarkers.messages)
    }

    /// A badge per fold, after its opening line: its hidden lines, and a
    /// button that opens it.
    /// From the folds themselves, not the spans, which are empty while the
    /// tokens are a keystroke behind.
    func foldBadges() -> [LineMarker] {
        guard let textView else { return [] }
        let text = textView.string as NSString
        return foldState.folds.compactMap { fold in
            guard fold.hidden.location > 0, fold.hidden.location <= text.length else { return nil }
            let opening = text.lineRange(for: NSRange(location: fold.hidden.location - 1, length: 0)).location
            let lines = fold.lineCount == 1 ? "1 line" : "\(fold.lineCount) lines"
            let hidden = fold.hidden
            return LineMarker(location: opening, kind: .folded, message: "⋯ \(lines)",
                              action: MarkerAction(title: "Unfold") { [weak self] in
                                  self?.foldState.unfold(hidden: hidden)
                                  self?.foldsChanged()
                              })
        }
    }

    /// A caret on a hidden line has no place on screen: it goes to the end
    /// of the fold's opening line, before the fold could open again around it.
    private func moveCaretOutOfFolds() {
        guard let textView else { return }
        let caret = textView.selectedRange()
        guard let fold = foldState.folds.first(where: { NSLocationInRange(caret.location, $0.hidden) }) else { return }
        textView.setSelectedRange(NSRange(location: max(0, fold.hidden.location - 1), length: 0))
    }

    private func lineCount(of span: FoldSpan) -> Int {
        guard let textView else { return 0 }
        var count = 0
        (textView.string as NSString).enumerateSubstrings(in: span.hidden, options: [.byLines, .substringNotRequired]) { _, _, _, _ in
            count += 1
        }
        return count
    }

    /// A folded span's triangle, pointing right; an open one's, pointing
    /// down, while the pointer is over the gutter.
    private func drawTriangle(for row: GutterRow) {
        guard let gutter, let span = foldSpans.first(where: { $0.openingLineStart == row.location }) else { return }
        let folded = foldState.isFolded(span)
        guard folded || gutter.isHovering else { return }
        let size = row.lineHeight * Self.triangleShare
        let configuration = NSImage.SymbolConfiguration(pointSize: size, weight: .semibold)
            .applying(NSImage.SymbolConfiguration(paletteColors: [.secondaryLabelColor]))
        guard let image = NSImage(systemSymbolName: folded ? "chevron.right" : "chevron.down",
                                  accessibilityDescription: folded ? "Unfold" : "Fold")?
            .withSymbolConfiguration(configuration) else { return }
        let rect = NSRect(x: (row.frame.width - image.size.width) / 2,
                          y: row.frame.minY + (row.lineHeight - image.size.height) / 2,
                          width: image.size.width, height: image.size.height)
        image.draw(in: rect, from: .zero, operation: .sourceOver, fraction: 1, respectFlipped: true, hints: nil)
    }
}
