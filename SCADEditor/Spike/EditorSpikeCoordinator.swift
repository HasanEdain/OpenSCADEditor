#if DEBUG
import AppKit
import os

/// Connects the spike's text view to its model: reanalyses after each edit,
/// colors each layout fragment from the analysis as TextKit 2 asks for it,
/// highlights the bracket pair at the caret, and hides folded paragraphs.
final class EditorSpikeCoordinator: NSObject, NSTextViewDelegate, NSTextContentManagerDelegate {

    private static let logger = Logger(subsystem: "com.npcdevelopment.scadeditor", category: "spike")

    let model: EditorSpikeModel
    weak var textView: NSTextView?
    private var shownVersion = -1
    private var hidden: Set<Int> = []
    private var pair: (SourceRange, SourceRange)?
    private var isRecoloring = false

    init(model: EditorSpikeModel) {
        self.model = model
    }

    func attach(_ textView: NSTextView, in scrollView: NSScrollView) {
        self.textView = textView
        scrollView.contentView.postsBoundsChangedNotifications = true
        NotificationCenter.default.addObserver(self, selector: #selector(viewportScrolled(_:)),
                                               name: NSView.boundsDidChangeNotification, object: scrollView.contentView)
        guard let layout = textView.textLayoutManager, let content = layout.textContentManager else {
            Self.logger.error("the text view has no TextKit 2 layout manager")
            return
        }
        content.delegate = self
        observeLiveResize(of: textView)
        layout.renderingAttributesValidator = { [weak self] manager, fragment in
            self?.color(fragment, in: manager)
        }
    }

    /// Takes the model's text when it was replaced, and its folds when they changed.
    func update(textVersion: Int, hiddenLines: Set<Int>) {
        guard let textView else { return }
        if textVersion != shownVersion {
            shownVersion = textVersion
            pair = nil
            textView.string = model.analysis.source.text
            recolor()
        }
        if hiddenLines != hidden {
            hidden = hiddenLines
            relayout()
        }
    }

    // MARK: Editing and the caret

    func textDidChange(_ notification: Notification) {
        guard let textView else { return }
        model.edited(textView.string)
        recolor()
    }

    func textViewDidChangeSelection(_ notification: Notification) {
        guard let textView else { return }
        let caret = textView.selectedRange()
        let source = model.analysis.source
        let found = caret.length == 0 ? source.offset(utf16: caret.location).flatMap {
            model.analysis.pairs.pair(atCaret: $0, in: source)
        } : nil
        guard found?.0 != pair?.0 || found?.1 != pair?.1 else { return }
        pair = found
        recolor()
    }

    // MARK: Folding

    /// Skips the paragraphs on folded lines.
    func textContentManager(_ textContentManager: NSTextContentManager, shouldEnumerate textElement: NSTextElement,
                            options: NSTextContentManager.EnumerationOptions = []) -> Bool {
        guard !hidden.isEmpty, let start = textElement.elementRange?.location,
              let offset = utf16Offset(of: start, in: textContentManager),
              let line = model.analysis.source.offset(utf16: offset).flatMap({ model.analysis.source.position(of: $0)?.line })
        else { return true }
        return !hidden.contains(line)
    }

    private func relayout() {
        guard let layout = textView?.textLayoutManager, let content = layout.textContentManager else { return }
        layout.invalidateLayout(for: content.documentRange)
        layout.textViewportLayoutController.layoutViewport()
        recolor()
    }

    /// Scrolling brings fragments into view that may predate the last edit.
    @objc func viewportScrolled(_ notification: Notification) {
        recolor()
    }

    // MARK: Coloring

    /// Colors the fragments in view from the current analysis. TextKit 2
    /// calls the validator once per fragment, when the fragment is first laid
    /// out, and never again: not after `invalidateRenderingAttributes`, which
    /// only clears them, nor after the layout is redone (checked offscreen:
    /// `Spikes/EditorNative.md`). So rendering attributes are never
    /// invalidated; an edit, a new caret pair, a fold or a scroll sets them
    /// again directly on what is in view, since one edit can change colors
    /// anywhere (opening a `/*`).
    ///
    /// Setting rendering attributes doesn't redraw a fragment (the second run
    /// showed a caret pair appear only where the selection had been drawn),
    /// so the viewport's layout is redone afterwards: that keeps the
    /// attributes and redraws. `isRecoloring` stops the redone layout's
    /// scroll notification from starting another pass.
    private func recolor() {
        guard !isRecoloring, let textView, let layout = textView.textLayoutManager,
              let viewport = layout.textViewportLayoutController.viewportRange else { return }
        isRecoloring = true
        defer { isRecoloring = false }
        model.noteRecolor()
        _ = layout.enumerateTextLayoutFragments(from: viewport.location, options: [.ensuresLayout]) { fragment in
            guard fragment.rangeInElement.location.compare(viewport.endLocation) == .orderedAscending else { return false }
            color(fragment, in: layout)
            return true
        }
        layout.invalidateLayout(for: viewport)
        layout.textViewportLayoutController.layoutViewport()
        // Diagnostic only, not for the product: marks every view under the
        // text view for redisplay, the private per-fragment views included,
        // to show whether a missing redraw is all that is wrong.
        func markAll(_ view: NSView) {
            view.needsDisplay = true
            view.subviews.forEach(markAll)
        }
        markAll(textView)
    }

    /// Colors one fragment: clears what it had, then sets each span's color
    /// and the caret's bracket pair.
    private func color(_ fragment: NSTextLayoutFragment, in layout: NSTextLayoutManager) {
        model.noteValidation()
        guard let content = layout.textContentManager,
              let start = utf16Offset(of: fragment.rangeInElement.location, in: content),
              let end = utf16Offset(of: fragment.rangeInElement.endLocation, in: content) else { return }
        let source = model.analysis.source
        guard let range = source.range(utf16: NSRange(location: start, length: end - start)) else { return }
        layout.setRenderingAttributes([.foregroundColor: NSColor.textColor], for: fragment.rangeInElement)
        for span in model.analysis.highlights.spans(overlapping: range) {
            guard let textRange = textRange(of: span.range, in: content) else { continue }
            layout.setRenderingAttributes([.foregroundColor: EditorSpikeTheme.color(for: span.style)], for: textRange)
        }
        for bracket in [pair?.0, pair?.1].compactMap({ $0 }) where range.start <= bracket.start && bracket.end <= range.end {
            guard let textRange = textRange(of: bracket, in: content) else { continue }
            layout.addRenderingAttribute(.backgroundColor, value: EditorSpikeTheme.pairBackground, for: textRange)
        }
    }

    // MARK: Locations

    private func utf16Offset(of location: any NSTextLocation, in content: NSTextContentManager) -> Int? {
        let offset = content.offset(from: content.documentRange.location, to: location)
        return offset == NSNotFound ? nil : offset
    }

    private func textRange(of range: SourceRange, in content: NSTextContentManager) -> NSTextRange? {
        guard let utf16 = model.analysis.source.utf16Range(of: range),
              let start = content.location(content.documentRange.location, offsetBy: utf16.location),
              let end = content.location(start, offsetBy: utf16.length) else { return nil }
        return NSTextRange(location: start, end: end)
    }
}
#endif
