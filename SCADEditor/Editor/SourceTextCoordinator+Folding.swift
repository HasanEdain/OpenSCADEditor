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
    var foldSpans: [FoldSpan] { foldSpanIndex.spans }

    /// The spans, and each by its opening line's start, for the gutter's rows.
    var foldSpanIndex: (spans: [FoldSpan], byLine: [Int: FoldSpan]) {
        guard let tokens = liveTokens, tokensMatchEditCount == editCount else { return ([], [:]) }
        if let cached = foldSpansCache, cached.generation == shownTokensGeneration { return (cached.spans, cached.byLine) }
        let pairs = tokens.pairs ?? BracketPairs(counting: tokens.tokens)
        let spans = FoldSpans.spans(tokens: tokens, pairs: pairs)
        let byLine = Dictionary(spans.map { ($0.openingLineStart, $0) }, uniquingKeysWith: { first, _ in first })
        foldSpansCache = (shownTokensGeneration, spans, byLine)
        return (spans, byLine)
    }

    func attachGutter() {
        guard let gutter else { return }
        gutter.drawRow = { [weak self] row in
            self?.drawLineNumber(for: row)
            self?.drawTriangle(for: row)
        }
        gutter.clickRow = { [weak self] row in self?.toggleFold(atLine: row.location) }
        attachLineSelection()
        (textView as? SourceNSTextView)?.requestCompletion = { [weak self] in self?.requestCompletion() }
        attachJumps()
        (textView as? SourceNSTextView)?.foldCommand = { [weak self] command in self?.perform(command) }
        (textView as? SourceNSTextView)?.revealFolds = { [weak self] range in
            guard let self, foldState.reveal(range) else { return }
            FoldLog.opened(because: "find showed a match at \(range)")
            foldsChanged()
        }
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
                foldsChanged(keeping: innermost.openingLineStart)
            }
        case .foldAll:
            foldState.foldAll(foldSpans)
            moveCaretOutOfFolds()
            foldsChanged()
        case .unfoldAll:
            foldState.unfoldAll()
            foldsChanged()
        }
    }

    func toggleFold(atLine location: Int) {
        guard let span = foldSpanIndex.byLine[location] else { return }
        if foldState.isFolded(span) {
            foldState.unfold(span)
            foldsChanged(keeping: span.openingLineStart)
        } else {
            fold(span)
        }
    }

    func fold(_ span: FoldSpan) {
        foldState.fold(span)
        moveCaretOutOfFolds()
        foldsChanged(keeping: span.openingLineStart)
    }

    /// Lays the text out again around the folds, and redraws the gutter and
    /// the badges. The line at `anchor` (UTF-16; the top line in view when
    /// `nil`) stays where it was on screen: TextKit 2 estimates the height
    /// of what isn't laid out, so laying out again moves everything, and
    /// the view would jump.
    func foldsChanged(keeping anchor: Int? = nil) {
        guard let textView, let layout = textView.textLayoutManager else { return }
        // Where the anchor line sits below the top of the view.
        let anchored = (anchor ?? topLineInView()).flatMap { location in
            lineTop(location).map { (location, $0 - textView.visibleRect.minY) }
        }
        layout.invalidateLayout(for: layout.documentRange)
        layout.textViewportLayoutController.layoutViewport()
        // Laying out around a new scroll position revises the estimates
        // again, so scroll until the anchor holds, a few times at most.
        if let (location, offset) = anchored {
            for _ in 0 ..< Self.anchorPasses {
                guard let top = lineTop(location) else { break }
                let shift = top - offset - textView.visibleRect.minY
                guard abs(shift) >= Self.anchorTolerance else { break }
                textView.scroll(NSPoint(x: textView.visibleRect.minX, y: textView.visibleRect.minY + shift))
                layout.textViewportLayoutController.layoutViewport()
            }
        }
        gutter?.needsDisplay = true
        setMarkers(lineMarkers.messages)
    }

    /// How many times laying out may move the anchor before it is left.
    private static let anchorPasses = 4
    /// How far, in points, the anchor may sit from where it was.
    private static let anchorTolerance: CGFloat = 0.5

    /// The start of the line at the top of the view.
    private func topLineInView() -> Int? {
        guard let textView, let layout = textView.textLayoutManager, let content = layout.textContentManager else { return nil }
        let point = CGPoint(x: 0, y: textView.visibleRect.minY - textView.textContainerOrigin.y)
        guard let fragment = layout.textLayoutFragment(for: point) else { return nil }
        return content.offset(from: content.documentRange.location, to: fragment.rangeInElement.location)
    }

    /// Where the line at `location` starts, in the text view, laying it out first.
    private func lineTop(_ location: Int) -> CGFloat? {
        guard let textView, let layout = textView.textLayoutManager, let content = layout.textContentManager,
              let start = content.location(content.documentRange.location, offsetBy: location) else { return nil }
        layout.ensureLayout(for: NSTextRange(location: start))
        guard let fragment = layout.textLayoutFragment(for: start) else { return nil }
        return fragment.layoutFragmentFrame.minY + textView.textContainerOrigin.y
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
            // The badge's icon is the ellipsis; the closer follows, as the fold hides it.
            return LineMarker(location: opening, kind: .folded, message: fold.closing.map { "\(lines)  \($0)" } ?? lines,
                              action: MarkerAction(title: "Unfold") { [weak self] in
                                  self?.foldState.unfold(hidden: hidden)
                                  self?.foldsChanged(keeping: opening)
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

    /// A folded span's triangle, pointing right; an open one's, pointing
    /// down, while the pointer is over the gutter.
    private func drawTriangle(for row: GutterRow) {
        guard let gutter, let span = foldSpanIndex.byLine[row.location] else { return }
        let folded = foldState.isFolded(span)
        guard folded || gutter.isHovering else { return }
        let size = row.lineHeight * Self.triangleShare
        let configuration = NSImage.SymbolConfiguration(pointSize: size, weight: .semibold)
            .applying(NSImage.SymbolConfiguration(paletteColors: [.secondaryLabelColor]))
        guard let image = NSImage(systemSymbolName: folded ? "chevron.right" : "chevron.down",
                                  accessibilityDescription: folded ? "Unfold" : "Fold")?
            .withSymbolConfiguration(configuration) else { return }
        let column = gutter.controlColumn(in: row)
        let rect = NSRect(x: column.minX + (column.width - image.size.width) / 2,
                          y: row.frame.minY + (row.lineHeight - image.size.height) / 2,
                          width: image.size.width, height: image.size.height)
        image.draw(in: rect, from: .zero, operation: .sourceOver, fraction: 1, respectFlipped: true, hints: nil)
    }
}
