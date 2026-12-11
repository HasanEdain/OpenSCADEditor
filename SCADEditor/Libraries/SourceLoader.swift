import Foundation

/// Finds and reads the file a `use` or `include` names, and the files
/// `import()` reads. Scope resolution asks one for each such statement,
/// evaluation for each import; tests give it files held in memory.
nonisolated protocol SourceLoader: Sendable {

    /// The file `name` (the text between `<` and `>`) leads to from `file`.
    func load(_ name: String, from file: SourceFileID) -> LoadedSource

    /// The bytes of the file at `url`, which `import()` reads.
    func contents(of url: URL) -> FileContents
}
