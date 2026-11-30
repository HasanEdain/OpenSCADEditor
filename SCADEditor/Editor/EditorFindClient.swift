import AppKit
import os

/// The find bar's client (`Spikes/FindInFolds.md`): hands the finder the
/// whole text, folded lines included, and selects through the text view, so
/// a match on a hidden line is a selection like any other and the editor
/// opens the fold holding it. Replacements go through the text view, so they
/// reach the document and undo as its own edits do.
///
/// Searching as you type runs in the background and reads `string` there,
/// so the text is a copy behind a lock, set on the main actor at every
/// change (`textChanged(_:)`), never the text view's own; everything else
/// the finder asks on the main actor. Holds the text view weakly: the text
/// view owns it.
nonisolated final class EditorFindClient: NSObject, NSTextFinderClient, @unchecked Sendable {

    @MainActor weak var textView: NSTextView?
    private let text: OSAllocatedUnfairLock<String>

    @MainActor init(textView: NSTextView) {
        self.textView = textView
        text = OSAllocatedUnfairLock(initialState: textView.string)
    }

    /// The text as it now is: the document's own value, so no copy is made.
    func textChanged(_ string: String) {
        text.withLock { $0 = string }
    }

    var string: String { text.withLock { $0 } }
    var isSelectable: Bool { true }
    var allowsMultipleSelection: Bool { true }
    var isEditable: Bool { MainActor.assumeIsolated { textView?.isEditable ?? false } }

    var firstSelectedRange: NSRange {
        MainActor.assumeIsolated { textView?.selectedRange() ?? NSRange(location: 0, length: 0) }
    }

    /// Crosses the main-actor boundary as `NSRange`, which is `Sendable`;
    /// `NSValue` isn't.
    var selectedRanges: [NSValue] {
        get {
            let ranges = MainActor.assumeIsolated { textView?.selectedRanges.map(\.rangeValue) ?? [] }
            return ranges.map { NSValue(range: $0) }
        }
        set {
            let ranges = newValue.map(\.rangeValue)
            MainActor.assumeIsolated { textView?.selectedRanges = ranges.map { NSValue(range: $0) } }
        }
    }

    /// The finder shows a match by scrolling to it; searching as you type,
    /// Find Next shows the match without selecting it, so this, not the
    /// selection, opens the folds holding it (`Spikes/FindInFolds.md`).
    func scrollRangeToVisible(_ range: NSRange) {
        MainActor.assumeIsolated {
            (textView as? SourceNSTextView)?.revealFolds?(range)
            textView?.scrollRangeToVisible(range)
        }
    }

    var visibleCharacterRanges: [NSValue] {
        let range: NSRange? = MainActor.assumeIsolated {
            guard let layout = textView?.textLayoutManager, let content = layout.textContentManager,
                  let viewport = layout.textViewportLayoutController.viewportRange else { return nil }
            let start = content.offset(from: content.documentRange.location, to: viewport.location)
            let end = content.offset(from: content.documentRange.location, to: viewport.endLocation)
            return NSRange(location: start, length: max(0, end - start))
        }
        return range.map { [NSValue(range: $0)] } ?? []
    }

    func contentView(at index: Int, effectiveCharacterRange outRange: NSRangePointer) -> NSView {
        MainActor.assumeIsolated {
            outRange.pointee = NSRange(location: 0, length: (textView?.string as NSString?)?.length ?? 0)
            return textView ?? NSView()
        }
    }

    /// Where `range` is drawn, in the text view, from the layout's own text
    /// segments: one rectangle per row it covers.
    func rects(forCharacterRange range: NSRange) -> [NSValue]? {
        let rects = MainActor.assumeIsolated { textView?.segmentRects(for: range) ?? [] }
        return rects.isEmpty ? nil : rects.map { NSValue(rect: $0) }
    }

    func shouldReplaceCharacters(inRanges ranges: [NSValue], with strings: [String]) -> Bool {
        MainActor.assumeIsolated { textView?.shouldChangeText(inRanges: ranges, replacementStrings: strings) ?? false }
    }

    func replaceCharacters(in range: NSRange, with string: String) {
        MainActor.assumeIsolated { textView?.textStorage?.replaceCharacters(in: range, with: string) }
    }

    func didReplaceCharacters() {
        MainActor.assumeIsolated { textView?.didChangeText() }
    }
}
