#if DEBUG
import AppKit
import SwiftUI

/// A TextKit 2 `NSTextView` showing the spike's document: colored through
/// rendering attributes, the bracket pair at the caret highlighted, and
/// folded lines hidden by skipping their paragraphs.
struct EditorSpikeTextView: NSViewRepresentable {

    let model: EditorSpikeModel

    func makeCoordinator() -> EditorSpikeCoordinator {
        EditorSpikeCoordinator(model: model)
    }

    func makeNSView(context: Context) -> NSScrollView {
        let textView = NSTextView(usingTextLayoutManager: true)
        textView.font = EditorSpikeTheme.font
        textView.isRichText = false
        textView.isAutomaticQuoteSubstitutionEnabled = false
        textView.isAutomaticDashSubstitutionEnabled = false
        textView.isAutomaticTextReplacementEnabled = false
        textView.allowsUndo = true
        textView.isVerticallyResizable = true
        textView.autoresizingMask = [.width]
        textView.delegate = context.coordinator

        let scrollView = NSScrollView()
        scrollView.hasVerticalScroller = true
        scrollView.documentView = textView
        context.coordinator.attach(textView, in: scrollView)
        return scrollView
    }

    func updateNSView(_ scrollView: NSScrollView, context: Context) {
        context.coordinator.update(textVersion: model.textVersion, hiddenLines: model.hiddenLines)
    }
}

#Preview {
    EditorSpikeTextView(model: EditorSpikeModel())
        .frame(width: 480, height: 320)
}
#endif
