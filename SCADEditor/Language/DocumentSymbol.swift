import Foundation

/// One of a file's own definitions, for the symbol menu: a module or
/// function at any depth of modules, or a top-level variable.
nonisolated struct DocumentSymbol: Hashable, Sendable, Identifiable {

    enum Kind: Hashable, Sendable {
        case module, function, variable
    }

    let name: String
    let kind: Kind
    /// How many modules it is defined inside: 0 at the top level.
    let depth: Int
    /// Its name, which choosing it selects.
    let nameRange: SourceRange
    /// The whole definition, which the caret is in while inside it.
    let range: SourceRange

    var id: SourceRange { nameRange }
}
