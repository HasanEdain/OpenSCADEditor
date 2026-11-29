import Foundation
import Observation

/// What the window's symbol menu shows and does: the file's definitions,
/// the one the caret is in, and how to go to one. The editor's coordinator
/// keeps it current and answers `reveal`.
@Observable
final class EditorNavigator {

    var symbols: [DocumentSymbol] = []
    var current: DocumentSymbol?
    /// Selects a definition's name in the editor and scrolls to it.
    @ObservationIgnored var reveal: (DocumentSymbol) -> Void = { _ in }
}
