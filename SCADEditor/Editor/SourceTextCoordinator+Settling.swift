import AppKit

/// An analysis's markers, settled against the caret (`MarkerSettling`): the
/// statement being typed shows nothing new until it is closed or the caret
/// leaves it, so moving the caret settles the same markers again.
extension SourceTextCoordinator {

    /// Shows a feed's markers if they come from an analysis not shown yet.
    func show(_ feed: MarkerFeed) {
        guard feed.generation != shownMarkerGeneration else { return }
        shownMarkerGeneration = feed.generation
        self.feed = feed
        shownBeforeFeed = lineMarkers.messages
        isFeedCurrent = true
        setMarkers(settled())
    }

    /// The caret moved: settle the shown analysis's markers again, unless the
    /// text has changed since it, when its offsets no longer hold and a new
    /// analysis is coming.
    func caretMoved() {
        guard isFeedCurrent else { return }
        let markers = settled()
        // Most moves change nothing; badges are placed again only when they do.
        guard markers.map(\.id) != lineMarkers.messages.map(\.id) else { return }
        setMarkers(markers)
    }

    private func settled() -> [LineMarker] {
        let caret = textView.map { $0.selectedRange().location }
        return MarkerSettling.settle(feed.markers, feed.settling, caret: caret, lastEdit: lastEdit,
                                     shown: shownBeforeFeed)
    }
}
