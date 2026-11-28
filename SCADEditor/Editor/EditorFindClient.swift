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

    var selectedRanges: [NSValue] {
        get { MainActor.assumeIsolated { textView?.selectedRanges ?? [] } }
        set { MainActor.assumeIsolated { textView?.selectedRanges = newValue } }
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
        MainActor.assumeIsolated {
            guard let layout = textView?.textLayoutManager, let content = layout.textContentManager,
                  let viewport = layout.textViewportLayoutController.viewportRange else { return [] }
            let start = content.offset(from: content.documentRange.location, to: viewport.location)
            let end = content.offset(from: content.documentRange.location, to: viewport.endLocation)
            return [NSValue(range: NSRange(location: start, length: max(0, end - start)))]
        }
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
        MainActor.assumeIsolated {
            guard let textView, let layout = textView.textLayoutManager, let content = layout.textContentManager,
                  let start = content.location(content.documentRange.location, offsetBy: range.location),
                  let end = content.location(start, offsetBy: range.length),
                  let textRange = NSTextRange(location: start, end: end) else { return nil }
            let origin = textView.textContainerOrigin
            var rects: [NSValue] = []
            layout.enumerateTextSegments(in: textRange, type: .standard, options: []) { _, frame, _, _ in
                rects.append(NSValue(rect: frame.offsetBy(dx: origin.x, dy: origin.y)))
                return true
            }
            return rects.isEmpty ? nil : rects
        }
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
