import AppKit

/// The file's definitions for the symbol menu (`DocumentSymbols`): kept in
/// the window's `EditorNavigator` with the one the caret is in; choosing
/// one, from the toolbar or the list ⌃6 opens at the caret, selects its
/// name and scrolls to it, opening a fold that hides it.
extension SourceTextCoordinator {

    func attachNavigator(_ navigator: EditorNavigator) {
        self.navigator = navigator
        navigator.reveal = { [weak self] symbol in self?.reveal(symbol) }
        navigator.rename = { [weak self] location in self?.showRename(at: location) }
        navigator.renameApart = { [weak self] location in self?.showRenameApart(at: location) }
        (textView as? SourceNSTextView)?.showDefinitionsMenu = { [weak self] in self?.showDefinitionsAtCaret() }
    }

    /// A newer analysis: its definitions. Not during SwiftUI's update of the view, which this is called from.
    func symbolsAnalysed() {
        let symbols = analysis.map { DocumentSymbols.symbols(in: $0.tree) } ?? []
        guard symbols != self.symbols else { return }
        self.symbols = symbols
        Task { @MainActor in
            self.navigator?.symbols = symbols
            self.symbolCaretMoved()
        }
    }

    /// The caret moved: the definition it is in.
    func symbolCaretMoved() {
        guard let navigator else { return }
        let current = caretOffset().flatMap { DocumentSymbols.innermost(at: $0, in: symbols) }
        if navigator.current != current { navigator.current = current }
    }

    /// Selects `symbol`'s name and scrolls to it, while the text before it is the text analysed.
    func reveal(_ symbol: DocumentSymbol) {
        guard let textView, let analysis, analysis.isCurrent(upTo: symbol.nameRange.end, in: SourceText(document.text)),
              let range = analysis.source.utf16Range(of: symbol.nameRange) else { return }
        textView.window?.makeFirstResponder(textView)
        textView.setSelectedRange(range)
        textView.scrollRangeToVisible(range)
    }

    /// ⌃6: the definitions as a menu at the caret; typing picks one, as in any menu.
    func showDefinitionsAtCaret() {
        guard let textView, let point = definitionsMenuPoint() else { return }
        definitionsMenu().popUp(positioning: nil, at: point, in: textView)
    }

    /// Where the ⌃6 menu opens, in the text view: under the caret's line,
    /// scrolled into view first so it is never past the window's edge.
    func definitionsMenuPoint() -> NSPoint? {
        guard let textView else { return nil }
        let anchor = textView.revealedPopoverAnchor(for: NSRange(location: textView.selectedRange().location, length: 0))
        return NSPoint(x: anchor.minX, y: textView.isFlipped ? anchor.maxY : anchor.minY)
    }

    func definitionsMenu() -> NSMenu {
        let menu = NSMenu(title: NavigateCommands.title)
        if symbols.isEmpty {
            let none = NSMenuItem(title: "No definitions", action: nil, keyEquivalent: "")
            none.isEnabled = false
            menu.addItem(none)
        }
        for symbol in symbols {
            let item = NSMenuItem(title: symbol.name, action: #selector(chooseDefinition(_:)), keyEquivalent: "")
            item.target = self
            item.indentationLevel = symbol.depth
            item.image = NSImage(systemSymbolName: SymbolMenuButton.icon(for: symbol.kind), accessibilityDescription: nil)
            item.representedObject = symbol
            menu.addItem(item)
        }
        return menu
    }

    @objc func chooseDefinition(_ sender: NSMenuItem) {
        guard let symbol = sender.representedObject as? DocumentSymbol else { return }
        reveal(symbol)
    }

    /// The caret, in the analysis's UTF-8 offsets, while the text up to it is the text analysed.
    private func caretOffset() -> SourceOffset? {
        guard let textView, let analysis, textView.selectedRanges.count == 1,
              let offset = analysis.source.offset(utf16: textView.selectedRange().location),
              analysis.isCurrent(upTo: offset, in: SourceText(document.text)) else { return nil }
        return offset
    }
}
