import AppKit
import Testing
@testable import SCADEditor

/// Coloring: the live tokens' styles, names from the analysis kept through
/// edits, shown as display attributes on the lines in view, never in the
/// text or undo.
@MainActor
@Suite("Syntax coloring — live tokens, named by the analysis, in view")
struct SyntaxColoringTests {

    private static let model = "// a box\nmodule box(s) cube(s);\nbox(2);\nx = \"t\";\n"

    private func named(_ text: String) -> LiveTokens {
        LiveTokens(SourceText(text)).named(by: DocumentAnalysis(text))
    }

    /// The style each token of `text` is shown in, by its text, the unstyled left out.
    private func styles(_ live: LiveTokens) -> [String: HighlightStyle] {
        Dictionary(live.tokens.indices.compactMap { index in
            live.style(at: index).map { (live.source.string(in: live.tokens[index].range), $0) }
        }, uniquingKeysWith: { first, _ in first })
    }

    // MARK: Naming

    @Test func anAnalysisNamesModulesFunctionsAndBuiltins() {
        let found = styles(named(Self.model))
        #expect(found["box"] == .module)
        #expect(found["cube"] == .builtin)
        #expect(found["module"] == .keyword)
        #expect(found["// a box"] == .comment)
        #expect(found["\"t\""] == .string)
        #expect(found["x"] == nil)                                   // a variable: plain
    }

    @Test func namesStayThroughAnEditExceptWhereItRelexed() {
        let edited = named(Self.model).updated(to: SourceText(Self.model + "box(3);\n"))
        let boxes = edited.tokens.indices.filter { edited.source.string(in: edited.tokens[$0].range) == "box" }
        #expect(boxes.prefix(2).allSatisfy { edited.style(at: $0) == .module })   // kept
        #expect(boxes.last.map { edited.style(at: $0) } == .some(nil))           // new: until analysed
        #expect(edited.pairs == nil)                                            // pairs are stale
    }

    @Test func anAnalysisOfOtherTextNamesNothing() {
        let live = LiveTokens(SourceText(Self.model)).named(by: DocumentAnalysis("box(1);"))
        #expect(live.names.allSatisfy { $0 == nil })
        #expect(live.pairs == nil)
    }

    @Test func theTokenizerNamesTheLatestText() async throws {
        let tokenizer = LiveTokenizer()
        tokenizer.textChanged(SourceText(Self.model))
        tokenizer.analysed(DocumentAnalysis(Self.model))
        for _ in 0 ..< 2_000 where tokenizer.latest?.pairs == nil { try await Task.sleep(for: .milliseconds(5)) }
        #expect(tokenizer.latest.map(styles)?["box"] == .module)
    }

    // MARK: In the text view

    private func editor(_ text: String) throws -> (NSTextView, SourceTextCoordinator, NSWindow) {
        let window = NSWindow(contentRect: NSRect(x: 0, y: 0, width: 600, height: 400),
                              styleMask: [.titled], backing: .buffered, defer: false)
        let scroll = NSScrollView(frame: NSRect(x: 0, y: 0, width: 600, height: 400))
        let textView = SourceNSTextView(usingTextLayoutManager: true)
        textView.frame = scroll.bounds
        scroll.documentView = textView
        window.contentView = scroll
        let coordinator = SourceTextCoordinator(document: SCADDocument(text: text))
        coordinator.attach(textView)
        coordinator.update(revision: 0, style: .standard)
        try #require(textView.textLayoutManager).textViewportLayoutController.layoutViewport()
        return (textView, coordinator, window)
    }

    private func attributes(_ textView: NSTextView, at text: String) -> [NSAttributedString.Key: Any] {
        let location = (textView.string as NSString).range(of: text).location
        return textView.textStorage?.attributes(at: location, effectiveRange: nil) ?? [:]
    }

    private func traits(_ attributes: [NSAttributedString.Key: Any]) -> NSFontTraitMask {
        (attributes[.font] as? NSFont).map { NSFontManager.shared.traits(of: $0) } ?? []
    }

    @Test func theLinesInViewAreColoredWithTheirCues() throws {
        let text = Self.model + "y = 1 @ 2;\n"
        let (textView, coordinator, _) = try editor(text)
        coordinator.show(named(text), generation: 1)
        #expect(traits(attributes(textView, at: "// a box")).contains(.italicFontMask))
        #expect(traits(attributes(textView, at: "module")).contains(.boldFontMask))
        #expect(attributes(textView, at: "@")[.underlineStyle] != nil)
        #expect(attributes(textView, at: "box(2)")[.foregroundColor] as? NSColor == SyntaxTheme.color(for: .module))
        #expect(attributes(textView, at: "y =")[.foregroundColor] as? NSColor == EditorStyle.standard.textColor)
    }

    /// Tokens can arrive before the text is first laid out (a window just
    /// opened): the view is laid out then, not left plain until a scroll.
    @Test func tokensArrivingBeforeTheFirstLayoutStillColor() {
        let textView = SourceNSTextView(usingTextLayoutManager: true)
        let coordinator = SourceTextCoordinator(document: SCADDocument(text: Self.model))
        coordinator.attach(textView)
        coordinator.update(revision: 0, style: .standard)
        coordinator.show(named(Self.model), generation: 1)
        #expect(traits(attributes(textView, at: "module")).contains(.boldFontMask))
    }

    /// Lines already colored for these tokens aren't colored again (a
    /// change of a paragraph's attributes makes TextKit lay it out again);
    /// new tokens color them afresh.
    @Test func coloredLinesArentColoredAgainWithoutAReason() throws {
        let (textView, coordinator, _) = try editor(Self.model)
        coordinator.show(named(Self.model), generation: 1)
        let storage = try #require(textView.textStorage)
        var edits = 0
        let observer = NotificationCenter.default.addObserver(forName: NSTextStorage.didProcessEditingNotification,
                                                              object: storage, queue: nil) { _ in edits += 1 }
        defer { NotificationCenter.default.removeObserver(observer) }
        coordinator.colorViewport()
        #expect(edits == 0)                                                       // nothing to do
        coordinator.show(named(Self.model), generation: 2)
        #expect(edits == 1)                                                       // new tokens: colored again
        #expect(traits(attributes(textView, at: "module")).contains(.boldFontMask))
    }

    @Test func coloringChangesNeitherTheTextNorUndo() throws {
        let (textView, coordinator, _) = try editor(Self.model)
        let undo = UndoManager()
        coordinator.undoManager = undo
        coordinator.show(named(Self.model), generation: 1)
        #expect(textView.string == Self.model)
        #expect(!undo.canUndo)
        #expect(coordinator.document.text == Self.model)
    }

    @Test func tokensOfOtherTextColorNothing() throws {
        let (textView, coordinator, _) = try editor(Self.model)
        coordinator.show(named("module m() {}"), generation: 1)
        #expect(!traits(attributes(textView, at: "module")).contains(.boldFontMask))
    }

    @Test func theBracketPairAtTheCaretIsHighlighted() throws {
        let (textView, coordinator, _) = try editor(Self.model)
        coordinator.show(named(Self.model), generation: 1)
        let open = (Self.model as NSString).range(of: "(2)").location
        textView.setSelectedRange(NSRange(location: open, length: 0))
        #expect(attributes(textView, at: "(2)")[.backgroundColor] as? NSColor == SyntaxTheme.bracketPairBackground)
        let close = (textView.textStorage?.attributes(at: open + 2, effectiveRange: nil) ?? [:])[.backgroundColor]
        #expect(close as? NSColor == SyntaxTheme.bracketPairBackground)
        textView.setSelectedRange(NSRange(location: 0, length: 0))
        #expect(attributes(textView, at: "(2)")[.backgroundColor] == nil)
    }

    /// What coloring the view costs the main thread on BOSL2's longest file
    /// (this build's configuration), printed for comparing.
    @Test(.enabled(if: PinnedLibrary.allFetched, "the pinned libraries aren't fetched"))
    func coloringTheViewOfALargeFile() throws {
        let text = try String(contentsOf: PinnedLibrary.repo.appending(path: "Libraries/BOSL2/gears.scad"), encoding: .utf8)
        let (_, coordinator, _) = try editor(text)
        // As in the window: the tokens are made from the document's own text.
        let tokens = named(coordinator.document.text)
        let clock = ContinuousClock()
        let first = clock.measure { coordinator.show(tokens, generation: 1) }
        let again = clock.measure { coordinator.colorViewport() }
        print("gears.scad: tokens shown and view colored in \(first), view colored again in \(again)")
    }

    /// With a family whose bold face is taller, a line with a bold keyword
    /// is as tall as one without: every line takes the shared height.
    @Test func everyLineIsTheSameHeightWhateverItsFaces() throws {
        let text = "module m() cube(1);\nx = 1;\n// note\ny = 2;"
        let (textView, coordinator, _) = try editor(text)
        let style = EditorStyle(family: "Helvetica Neue", size: 13, weight: .regular, isItalic: false,
                                textColor: .textColor, backgroundColor: .textBackgroundColor, insertionPointColor: .textColor)
        coordinator.update(revision: 0, style: style)
        coordinator.show(named(text), generation: 1)
        let layout = try #require(textView.textLayoutManager)
        layout.ensureLayout(for: layout.documentRange)
        var heights: [CGFloat] = []
        layout.enumerateTextLayoutFragments(from: layout.documentRange.location, options: []) { fragment in
            if fragment.rangeInElement.isEmpty == false { heights.append(fragment.layoutFragmentFrame.height) }
            return true
        }
        #expect(heights.count >= 4)
        #expect(Set(heights.map { $0.rounded() }).count == 1, "\(heights)")
        #expect(heights.first.map { abs($0 - style.lineHeight) < 1 } == true)
    }

    @Test func typedTextStartsPlain() throws {
        let (textView, coordinator, _) = try editor(Self.model)
        coordinator.show(named(Self.model), generation: 1)
        let typing = coordinator.textView(textView, shouldChangeTypingAttributes: [:],
                                          toAttributes: attributes(textView, at: "module"))
        #expect(!traits(typing).contains(.boldFontMask))
        #expect(typing[.foregroundColor] as? NSColor == EditorStyle.standard.textColor)
    }
}
