import Foundation

/// A file read whole, for `import()`: its bytes, or why there are none.
nonisolated enum FileContents: Sendable, Equatable {
    /// Its bytes; a folder reads as none, as OpenSCAD reads one.
    case read(Data)
    /// It exists, but the app may not read it without a grant.
    case needsAccess
    /// Nothing is there, or it couldn't be read.
    case missing
}
