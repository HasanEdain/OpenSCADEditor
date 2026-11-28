import AppKit

/// Selecting whole lines from the gutter's numbers: a click selects the
/// row's line, newline included; a drag every line from the row pressed to
/// the row under the pointer; with shift, joined to the selection there was.
/// A folded block's row stands for the block, so it selects the hidden lines
/// too and leaves them folded.
extension SourceTextCoordinator {

    func attachLineSelection() {
        gutter?.selectRows = { [weak self] from, to, base in self?.selectLines(from: from, to: to, base: base) }
    }

    /// What a row shows: its line, and any folded lines after it.
    func lineRange(ofRow row: GutterRow) -> NSRange {
        let starts = lineStarts
        var end = starts.end(ofLineHolding: row.location)
        while let hiddenEnd = foldState.endOfHidden(holding: end), hiddenEnd > end { end = hiddenEnd }
        return NSRange(location: row.location, length: end - row.location)
    }

    func selectLines(from: GutterRow, to: GutterRow, base: NSRange?) {
        guard let textView else { return }
        var range = NSUnionRange(lineRange(ofRow: from), lineRange(ofRow: to))
        if let base { range = NSUnionRange(range, base) }
        // The selection covers folded lines on purpose: it opens none.
        isSelectingLines = true
        textView.setSelectedRange(range)
        isSelectingLines = false
    }
}
