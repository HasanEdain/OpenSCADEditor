import Foundation

/// Finds and reads the file a `use` or `include` names. Scope resolution
/// asks one for each such statement; tests give it files held in memory.
nonisolated protocol SourceLoader: Sendable {

    /// The file `name` (the text between `<` and `>`) leads to from `file`.
    func load(_ name: String, from file: SourceFileID) -> LoadedSource
}
