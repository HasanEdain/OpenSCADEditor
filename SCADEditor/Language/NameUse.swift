import Foundation

/// One use of a name, and what it resolves to.
nonisolated struct NameUse: Hashable, Sendable {

    enum Resolution: Hashable, Sendable {
        /// The definition whose name is at this range.
        case binding(FileRange)
        /// A `$` variable its callers set: which definition depends on the call.
        case dynamic
        /// No definition in this file: a built-in, one a `use` or `include`
        /// may supply, or an unknown name.
        case unresolved
    }

    let name: String
    let namespace: Namespace
    /// The name's token in its file.
    let location: FileRange
    let resolution: Resolution

    var range: SourceRange { location.range }
}
