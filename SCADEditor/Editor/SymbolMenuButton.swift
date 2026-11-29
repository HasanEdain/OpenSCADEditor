import SwiftUI

/// The toolbar's symbol menu: titled with the definition the caret is in,
/// it lists the file's definitions in file order, those inside a module
/// indented under it; choosing one goes to it. ⌃6 opens the same list at
/// the caret (`NavigateCommands`).
struct SymbolMenuButton: View {

    let navigator: EditorNavigator

    var body: some View {
        Menu {
            if navigator.symbols.isEmpty {
                Text("No definitions")
            }
            ForEach(navigator.symbols) { symbol in
                Button {
                    navigator.reveal(symbol)
                } label: {
                    Label(Self.indent(symbol) + symbol.name, systemImage: Self.icon(for: symbol.kind))
                }
            }
        } label: {
            Label(navigator.current?.name ?? Self.placeholder, systemImage: Self.icon(for: navigator.current?.kind))
                .labelStyle(.titleAndIcon)
        }
        .help("Go to a definition in this file (⌃6)")
    }

    /// An em space per level, so a nested definition sits under its module.
    static func indent(_ symbol: DocumentSymbol) -> String {
        String(repeating: "\u{2003}", count: symbol.depth)
    }

    static func icon(for kind: DocumentSymbol.Kind?) -> String {
        switch kind {
        case .module: "m.square"
        case .function: "f.square"
        case .variable: "v.square"
        case nil: "list.bullet"
        }
    }

    private static let placeholder = "Definitions"
}

private func previewNavigator(_ symbols: [(String, DocumentSymbol.Kind, Int)], current: Int?) -> EditorNavigator {
    let navigator = EditorNavigator()
    navigator.symbols = symbols.enumerated().compactMap { index, entry in
        guard let range = SourceRange(start: SourceOffset(utf8: index * 10), end: SourceOffset(utf8: index * 10 + 5)) else { return nil }
        return DocumentSymbol(name: entry.0, kind: entry.1, depth: entry.2, nameRange: range, range: range)
    }
    navigator.current = current.flatMap { navigator.symbols[safe: $0] }
    return navigator
}

#Preview("In a module") {
    SymbolMenuButton(navigator: previewNavigator([("size", .variable, 0), ("gear", .module, 0), ("tooth", .module, 1),
                                                  ("pitch", .function, 0)], current: 1))
        .padding()
}

#Preview("Outside any definition") {
    SymbolMenuButton(navigator: previewNavigator([("size", .variable, 0)], current: nil))
        .padding()
}

#Preview("An empty file") {
    SymbolMenuButton(navigator: previewNavigator([], current: nil))
        .padding()
}
