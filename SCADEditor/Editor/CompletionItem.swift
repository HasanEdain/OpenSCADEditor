import Foundation

/// One name the completion list offers: what it is, and where it is defined.
nonisolated struct CompletionItem: Hashable, Sendable, Identifiable {
    let name: String
    let namespace: Namespace
    /// Defined by OpenSCAD rather than in a file.
    let isBuiltin: Bool
    /// Where it is defined, for the list: `line 12` in the document, `lib.scad:3` in another file; `nil` for a built-in.
    let origin: String?
    /// Its definition, `nil` for a built-in: what completing a call of it reads its parameters from.
    let definition: FileRange?

    var id: String { "\(namespace) \(name)" }
}
