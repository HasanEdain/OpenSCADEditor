import AppKit

/// A render's messages on their lines (`RenderMarkers`): placed once per
/// finished render on the text now, beside the analysis's markers.
extension SourceTextCoordinator {

    /// Shows a render's markers if they come from a render not shown yet.
    func show(_ feed: RenderMarkerFeed) {
        guard feed.generation != shownRenderGeneration, let textView else { return }
        shownRenderGeneration = feed.generation
        renderMarkers = RenderMarkers.place(feed.messages, rendered: feed.text, current: textView.string)
        setMarkers(lineMarkers.messages)
    }
}
