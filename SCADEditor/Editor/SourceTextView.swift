import AppKit
import SwiftUI

/// A document's text in a native TextKit 2 text view: plain text, styled by
/// the environment's `EditorAppearance`, soft-wrapped at the view's edge,
/// with the column guide from Settings, undoing through the document's
/// undo manager (`SourceTextCoordinator`).
struct SourceTextView: NSViewRepresentable {

    let document: SCADDocument
    var markers: MarkerFeed = .none
    @Environment(EditorAppearance.self) private var appearance
    @AppStorage(ColumnGuide.storageKey) private var guideColumn = ColumnGuide.defaultColumn

    func makeCoordinator() -> SourceTextCoordinator {
        SourceTextCoordinator(document: document)
    }

    func makeNSView(context: Context) -> NSScrollView {
        let textView = SourceNSTextView(usingTextLayoutManager: true)
        textView.isRichText = false
        textView.allowsUndo = true
        textView.isAutomaticQuoteSubstitutionEnabled = false
        textView.isAutomaticDashSubstitutionEnabled = false
        textView.isAutomaticTextReplacementEnabled = false
        textView.isAutomaticSpellingCorrectionEnabled = false
        textView.isVerticallyResizable = true
        textView.autoresizingMask = [.width]
        context.coordinator.attach(textView)

        let scrollView = NSScrollView()
        scrollView.hasVerticalScroller = true
        scrollView.documentView = textView
        return scrollView
    }

    func updateNSView(_ scrollView: NSScrollView, context: Context) {
        context.coordinator.undoManager = context.environment.undoManager
        context.coordinator.update(revision: document.revision, style: appearance.style, guideColumn: guideColumn)
        context.coordinator.show(markers)
    }
}

#Preview("A model") {
    SourceTextView(document: SCADDocument(text: "// A box\nsize = 10;\ncube(size);\n"))
        .environment(EditorAppearance())
        .frame(width: 480, height: 320)
}

#Preview("Empty") {
    SourceTextView(document: SCADDocument())
        .environment(EditorAppearance())
        .frame(width: 480, height: 320)
}

#Preview("Large italic serif style") {
    SourceTextView(document: SCADDocument(text: "cube(10);\n"))
        .environment(EditorAppearance(style: EditorStyle(
            family: "Times New Roman", size: 24, weight: .bold, isItalic: true,
            textColor: .systemBlue, backgroundColor: .windowBackgroundColor, insertionPointColor: .systemRed)))
        .frame(width: 480, height: 320)
}
