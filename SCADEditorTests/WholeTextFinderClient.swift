import AppKit

/// For `spike-find-in-folds`: a find bar client over a text view that hands
/// the finder the whole text, folded lines included, and selects through
/// the text view, so a match on a hidden line reaches the editor's fold
/// handling like any selection.
@MainActor
final class WholeTextFinderClient: NSObject, NSTextFinderClient {

    let textView: NSTextView

    init(textView: NSTextView) {
        self.textView = textView
    }

    var string: String { textView.string }
    var isSelectable: Bool { true }
    var allowsMultipleSelection: Bool { true }
    var isEditable: Bool { textView.isEditable }

    var firstSelectedRange: NSRange { textView.selectedRange() }

    var selectedRanges: [NSValue] {
        get { textView.selectedRanges }
        set { textView.selectedRanges = newValue }
    }

    func scrollRangeToVisible(_ range: NSRange) { textView.scrollRangeToVisible(range) }

    var visibleCharacterRanges: [NSValue] {
        guard let layout = textView.textLayoutManager, let content = layout.textContentManager,
              let viewport = layout.textViewportLayoutController.viewportRange else { return [] }
        let start = content.offset(from: content.documentRange.location, to: viewport.location)
        let end = content.offset(from: content.documentRange.location, to: viewport.endLocation)
        return [NSValue(range: NSRange(location: start, length: max(0, end - start)))]
    }

    func contentView(at index: Int, effectiveCharacterRange outRange: NSRangePointer) -> NSView {
        outRange.pointee = NSRange(location: 0, length: (textView.string as NSString).length)
        return textView
    }

    func rects(forCharacterRange range: NSRange) -> [NSValue]? {
        guard let window = textView.window else { return nil }
        let onScreen = textView.firstRect(forCharacterRange: range, actualRange: nil)
        let inWindow = window.convertFromScreen(onScreen)
        return [NSValue(rect: textView.convert(inWindow, from: nil))]
    }

    func shouldReplaceCharacters(inRanges ranges: [NSValue], with strings: [String]) -> Bool {
        textView.shouldChangeText(inRanges: ranges, replacementStrings: strings)
    }

    func replaceCharacters(in range: NSRange, with string: String) {
        textView.textStorage?.replaceCharacters(in: range, with: string)
    }

    func didReplaceCharacters() { textView.didChangeText() }
}
