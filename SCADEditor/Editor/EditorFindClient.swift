import AppKit

/// The find bar's client (`Spikes/FindInFolds.md`): hands the finder the
/// text view's whole text, folded lines included, and selects through the
/// text view, so a match on a hidden line is a selection like any other and
/// the editor opens the fold holding it. Replacements go through the text
/// view, so they reach the document and undo as its own edits do. Holds the
/// text view weakly: the text view owns it.
final class EditorFindClient: NSObject, NSTextFinderClient {

    weak var textView: NSTextView?

    init(textView: NSTextView) {
        self.textView = textView
    }

    var string: String { textView?.string ?? "" }
    var isSelectable: Bool { true }
    var allowsMultipleSelection: Bool { true }
    var isEditable: Bool { textView?.isEditable ?? false }

    var firstSelectedRange: NSRange { textView?.selectedRange() ?? NSRange(location: 0, length: 0) }

    var selectedRanges: [NSValue] {
        get { textView?.selectedRanges ?? [] }
        set { textView?.selectedRanges = newValue }
    }

    func scrollRangeToVisible(_ range: NSRange) { textView?.scrollRangeToVisible(range) }

    var visibleCharacterRanges: [NSValue] {
        guard let layout = textView?.textLayoutManager, let content = layout.textContentManager,
              let viewport = layout.textViewportLayoutController.viewportRange else { return [] }
        let start = content.offset(from: content.documentRange.location, to: viewport.location)
        let end = content.offset(from: content.documentRange.location, to: viewport.endLocation)
        return [NSValue(range: NSRange(location: start, length: max(0, end - start)))]
    }

    func contentView(at index: Int, effectiveCharacterRange outRange: NSRangePointer) -> NSView {
        outRange.pointee = NSRange(location: 0, length: (string as NSString).length)
        return textView ?? NSView()
    }

    func rects(forCharacterRange range: NSRange) -> [NSValue]? {
        guard let textView, let window = textView.window else { return nil }
        let onScreen = textView.firstRect(forCharacterRange: range, actualRange: nil)
        let inView = textView.convert(window.convertFromScreen(onScreen), from: nil)
        return [NSValue(rect: inView)]
    }

    func shouldReplaceCharacters(inRanges ranges: [NSValue], with strings: [String]) -> Bool {
        textView?.shouldChangeText(inRanges: ranges, replacementStrings: strings) ?? false
    }

    func replaceCharacters(in range: NSRange, with string: String) {
        textView?.textStorage?.replaceCharacters(in: range, with: string)
    }

    func didReplaceCharacters() { textView?.didChangeText() }
}
