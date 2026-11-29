import Foundation

/// The completion list while it is open: what it offers, which one is
/// chosen, and where the name being completed starts (UTF-16).
nonisolated struct CompletionSession: Equatable, Sendable {

    let items: [CompletionItem]
    let wordStart: Int
    private(set) var selected: Int = 0

    /// `nil` when there is nothing to offer: the list doesn't open.
    init?(items: [CompletionItem], wordStart: Int, keeping previous: CompletionItem? = nil) {
        guard !items.isEmpty else { return nil }
        self.items = items
        self.wordStart = wordStart
        // Narrowing keeps the choice while it is still offered.
        selected = previous.flatMap { kept in items.firstIndex { $0.id == kept.id } } ?? 0
    }

    var selectedItem: CompletionItem? { items[safe: selected] }

    /// Moves the choice by `step` rows, stopping at the first and last.
    mutating func move(by step: Int) {
        selected = min(max(0, selected + step), items.count - 1)
    }
}
