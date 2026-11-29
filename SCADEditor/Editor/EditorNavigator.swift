import Foundation
import Observation

/// What the window's symbol menu shows and does: the file's definitions,
/// the one the caret is in, and how to go to one; and how a line marker's
/// **Rename…** reaches the editor. The editor's coordinator keeps it current
/// and answers `reveal` and `rename`.
@Observable
final class EditorNavigator {

    var symbols: [DocumentSymbol] = []
    var current: DocumentSymbol?
    /// Selects a definition's name in the editor and scrolls to it.
    @ObservationIgnored var reveal: (DocumentSymbol) -> Void = { _ in }
    /// Opens the rename popover for the name at a UTF-16 offset.
    @ObservationIgnored var rename: (Int) -> Void = { _ in }
    /// Opens the popover renaming a variable apart at the overwrite whose name is at a UTF-16 offset.
    @ObservationIgnored var renameApart: (Int) -> Void = { _ in }
}
