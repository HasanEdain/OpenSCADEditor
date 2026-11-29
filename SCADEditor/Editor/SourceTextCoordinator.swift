import AppKit
import SwiftUI

/// Connects a text view to its document: hands the text view the
/// document's undo manager, so typing undoes and redoes through it (a typed
/// run is one step, as the text view coalesces typing) and SwiftUI knows to
/// save; passes each edit to the document; shows text replaced from outside;
/// and applies the editor style.
final class SourceTextCoordinator: NSObject, NSTextViewDelegate, NSTextStorageDelegate {

    let document: SCADDocument
    /// The window's undo manager, which SwiftUI gives the document.
    var undoManager: UndoManager?
    private(set) weak var textView: NSTextView?
    private var shownRevision: Int?
    private(set) var appliedStyle: EditorStyle?
    private(set) var guideColumn = ColumnGuide.defaultColumn
    /// How opaque the letters past the guide are (`ColumnGuide.dimStorageKey`).
    private(set) var guideDim = ColumnGuide.defaultDim
    /// The syntax colors, with the user's choices (`ThemeOverrides`).
    private(set) var theme = SyntaxTheme.standard
    let guideView = ColumnGuideView()
    /// The gutter beside the text, when the text view has one.
    var gutter: EditorGutter? { textView?.enclosingScrollView?.verticalRulerView as? EditorGutter }
    /// The document's line markers, and the badge shown for each line in view.
    var lineMarkers = LineMarkers()
    var markerViews: [Int: NSHostingView<LineMarkerBadge>] = [:]
    var isObservingScrolling = false
    var isPlacingMarkers = false
    /// Which analysis's markers are shown (`MarkerFeed.generation`).
    var shownMarkerGeneration = MarkerFeed.none.generation
    /// The analysis's markers shown, the markers on screen when they came,
    /// and whether the text is still the one analysed: settling them again
    /// as the caret moves (`SourceTextCoordinator+Settling`).
    var feed = MarkerFeed.none
    var shownBeforeFeed: [LineMarker] = []
    var isFeedCurrent = true
    /// Where the last edit ended (UTF-16), so settling knows what is being
    /// typed; `nil` before the first.
    var lastEdit: Int?
    /// The live tokens colored, and which update they came from
    /// (`SourceTextCoordinator+Coloring`).
    var liveTokens: LiveTokens?
    var shownTokensGeneration = 0
    /// Counts edits to the characters, and the count at which the live
    /// tokens were found to be of the text shown: an integer check, so
    /// coloring on scroll never compares the whole text.
    var editCount = 0
    var tokensMatchEditCount: Int?
    /// What the colored lines were colored for, the offsets colored, and the
    /// bracket pair highlighted (`SourceTextCoordinator+Coloring`).
    var coloredKey: ColoringKey?
    var coloredOffsets = IndexSet()
    var highlightedPair: [NSRange] = []
    /// The live tokens' brackets counted, for the update they came from.
    var countedPairs: (generation: Int, pairs: BracketPairs)?
    /// The space given under lines for their markers, by line start.
    var markerRows: [Int: CGFloat] = [:]
    /// One hosting controller reused to measure badges, and the sizes it
    /// measured, by what a badge shows: making one per badge per scroll
    /// exhausted SwiftUI's graph in a file with thousands of markers.
    let badgeSizer = NSHostingController(rootView: LineMarkerBadge(group: LineMarkerGroup(lineStart: 0, markers: []),
                                                                  height: 0))
    var badgeSizes: [BadgeSizeKey: CGSize] = [:]
    /// The closers typing inserted, and whether one is being inserted
    /// (`SourceTextCoordinator+AutoClosing`).
    var autoClosing = AutoClosing()
    var isAutoClosing = false
    /// What is folded, and the spans that can fold for the token update they
    /// came from (`SourceTextCoordinator+Folding`).
    var foldState = FoldState()
    var foldSpansCache: (generation: Int, spans: [FoldSpan], byLine: [Int: FoldSpan])?
    /// Whether the gutter numbers the lines (`LineNumbers.storageKey`), where
    /// the lines start, found again once per edit, and the caret's line, its
    /// number drawn apart (`SourceTextCoordinator+LineNumbers`).
    private(set) var showsLineNumbers = LineNumbers.shownByDefault
    var lineStartsCache: (editCount: Int, starts: LineStarts)?
    var numberedCaretLine: Int?
    /// Whether the gutter is selecting lines, which may cover folds and opens none.
    var isSelectingLines = false
    /// The latest analysis, and the completion list: open, waiting to open,
    /// or inserting (`SourceTextCoordinator+Completion`).
    var analysis: DocumentAnalysis?
    var shownAnalysisGeneration = 0
    var completion: CompletionSession?
    var completionRequest: CompletionRequest?
    var completionWait: Task<Void, Never>?
    var isAcceptingCompletion = false
    lazy var completionPanel = CompletionPanel()
    /// A completed call's placeholders, and their tokens (`SourceTextCoordinator+Placeholders`).
    var placeholders: Placeholders?
    lazy var placeholderTokens = PlaceholderTokensView()
    /// The file's definitions, and the window's symbol menu (`SourceTextCoordinator+Symbols`).
    var symbols: [DocumentSymbol] = []
    weak var navigator: EditorNavigator?
    /// Jumps to definitions: where they left from, the note shown, and the ⌘ underline
    /// (`SourceTextCoordinator+Jump`).
    var jumpHistory = JumpHistory()
    var definitionPopover: NSPopover?
    var definitionNote: String?
    lazy var linkUnderline = LinkUnderlineView()

    init(document: SCADDocument) {
        self.document = document
    }

    func attach(_ textView: NSTextView) {
        self.textView = textView
        textView.delegate = self
        textView.textStorage?.delegate = self
        textView.textLayoutManager?.textContentManager?.delegate = self
        attachGutter()
        if let sourceView = textView as? SourceNSTextView {
            sourceView.overlay = guideView
            sourceView.viewportLaidOut = { [weak self] in
                // After the layout pass, never inside it: badges follow the
                // lines' real positions, and the lines in view are colored.
                Task { @MainActor in
                    self?.placeMarkers()
                    self?.colorViewport()
                    self?.gutter?.needsDisplay = true
                    self?.refreshCompletion()
                    self?.drawPlaceholders()
                }
            }
        } else {
            textView.addSubview(guideView)
        }
        textView.postsFrameChangedNotifications = true
        NotificationCenter.default.addObserver(self, selector: #selector(textViewResized(_:)),
                                               name: NSView.frameDidChangeNotification, object: textView)
        #if DEBUG
        NotificationCenter.default.addObserver(self, selector: #selector(showSampleMarkers(_:)),
                                               name: SampleMarkers.notification, object: nil)
        #endif
    }

    #if DEBUG
    @objc private func showSampleMarkers(_ notification: Notification) {
        guard let textView else { return }
        setMarkers(SampleMarkers.markers(for: textView.string as NSString))
    }
    #endif

    /// Shows the document's text when it was replaced from outside (not by
    /// undo: setting the text directly registers nothing), and the style,
    /// theme and column guide when they changed.
    func update(revision: Int, style: EditorStyle, theme: SyntaxTheme = .standard,
                guideColumn: Int = ColumnGuide.defaultColumn, guideDim: Double = ColumnGuide.defaultDim,
                showsLineNumbers: Bool = LineNumbers.shownByDefault) {
        guard let textView else { return }
        if revision != shownRevision {
            shownRevision = revision
            textView.string = document.text
        }
        if style != appliedStyle {
            appliedStyle = style
            apply(style, to: textView)
        }
        if guideColumn != self.guideColumn || guideDim != self.guideDim || theme != self.theme {
            self.guideColumn = guideColumn
            self.guideDim = guideDim
            self.theme = theme
            // Colors, and the dimming past the guide, are set by coloring: color again.
            colorViewport()
        }
        if showsLineNumbers != self.showsLineNumbers {
            self.showsLineNumbers = showsLineNumbers
            sizeGutter()
        }
        placeGuide()
    }

    /// Lays the guide over the text from its column to the right edge, the
    /// full height of the text.
    func placeGuide() {
        guard let textView, let font = textView.font else { return }
        let x = ColumnGuide.x(column: guideColumn, font: font, textOriginX: textView.textContainerOrigin.x,
                              padding: textView.textContainer?.lineFragmentPadding ?? 0)
        let frame = NSRect(x: x, y: 0, width: max(0, textView.bounds.width - x), height: textView.bounds.height)
        if guideView.frame != frame { guideView.frame = frame }
    }

    @objc private func textViewResized(_ notification: Notification) {
        placeGuide()
        // The text is laid out for the new width after this; place markers and
        // color the view then (the first sizing is when a viewport first exists).
        Task { @MainActor in
            self.placeMarkers()
            self.colorViewport()
        }
    }

    private func apply(_ style: EditorStyle, to textView: NSTextView) {
        let font = style.font
        textView.font = font
        sizeGutter()
        textView.textColor = style.textColor
        textView.backgroundColor = style.backgroundColor
        textView.insertionPointColor = style.insertionPointColor
        textView.typingAttributes = [.font: font, .foregroundColor: style.textColor]
        // Setting the font restyles the whole text; color what is in view again.
        coloredKey = nil
        colorViewport()
    }

    // MARK: NSTextViewDelegate

    func undoManager(for view: NSTextView) -> UndoManager? {
        undoManager
    }

    func textViewDidChangeSelection(_ notification: Notification) {
        if let textView {
            autoClosing.caretMoved(to: textView.selectedRange())
            // One selection opens the folds it reaches into, as a find match
            // does; several (Find All) open none.
            if !isSelectingLines, textView.selectedRanges.count == 1, foldState.reveal(textView.selectedRange()) {
                FoldLog.opened(because: "the selection \(textView.selectedRange()) reached into it")
                foldsChanged()
            }
        }
        caretMoved()
        lineNumbersCaretMoved()
        completionCaretMoved()
        placeholdersCaretMoved()
        symbolCaretMoved()
        closeDefinitionNote()
        colorViewport()
    }

    /// Typed text starts plain, never in the style of the token beside it;
    /// the live tokens color it a moment later.
    func textView(_ textView: NSTextView, shouldChangeTypingAttributes oldTypingAttributes: [String: Any] = [:],
                  toAttributes newTypingAttributes: [NSAttributedString.Key: Any] = [:]) -> [NSAttributedString.Key: Any] {
        theme.attributes(for: nil, font: appliedStyle?.font ?? EditorStyle.standard.font,
                               textColor: appliedStyle?.textColor ?? .textColor)
    }

    // MARK: NSTextStorageDelegate

    /// The exact characters changed, before the storage widens the edited
    /// range to whole paragraphs as it fixes attributes: what tracks
    /// positions closely (inserted closers, folds) moves with this.
    func textStorage(_ textStorage: NSTextStorage, willProcessEditing editedMask: NSTextStorageEditActions,
                     range editedRange: NSRange, changeInLength delta: Int) {
        guard editedMask.contains(.editedCharacters) else { return }
        // The finder hears of changes through the text view before them; a
        // text replaced from outside (opened, reverted) is heard of here.
        (textView as? SourceNSTextView)?.finder.noteClientStringWillChange()
        autoClosing.textEdited(in: editedRange, changeInLength: delta)
        placeholdersEdited(in: editedRange, changeInLength: delta)
        jumpHistory.textEdited(in: editedRange, changeInLength: delta)
        if foldState.textEdited(in: editedRange, changeInLength: delta) {
            FoldLog.opened(because: "an edit of \(editedRange) touched it")
            // Not inside the storage's editing: lay out again after it.
            Task { @MainActor in self.foldsChanged() }
        }
    }

    /// Every change to the characters reaches the document: typing, and undo
    /// and redo too, which change the storage without a text-did-change
    /// notification.
    func textStorage(_ textStorage: NSTextStorage, didProcessEditing editedMask: NSTextStorageEditActions,
                     range editedRange: NSRange, changeInLength delta: Int) {
        guard editedMask.contains(.editedCharacters) else { return }
        document.edited(textStorage.string)
        // The find bar's copy, which its background search reads: the same value.
        (textView as? SourceNSTextView)?.findClient.textChanged(document.text)
        lineMarkers.textEdited(in: editedRange, changeInLength: delta)
        markerRowsEdited(in: editedRange, changeInLength: delta, in: textStorage)
        isFeedCurrent = false
        lastEdit = NSMaxRange(editedRange)
        editCount += 1
        // Layout catches up with the edit after this; place markers, and number the lines, then.
        Task { @MainActor in
            self.placeMarkers()
            self.lineNumbersEdited()
        }
        completionTextEdited(inserted: delta > 0)
    }
}
