import Foundation

/// The command lines the app passes to OpenSCAD. Paths are absolute, so the
/// result doesn't depend on the working directory.
nonisolated enum OpenSCADArguments {

    static func version() -> [String] {
        ["--version"]
    }

    /// Renders `input` to a binary STL at `output` with `backend`: a
    /// fortieth of ASCII's read time (an 11,180-triangle model read in 10 ms
    /// against 430), and OpenSCAD's own numbers rather than printed decimals.
    /// Each of `features` is enabled (`--enable=<name>`): the experimental
    /// features OpenSCAD's own preferences turn on, which its command line
    /// otherwise ignores (`OpenSCADFeatureAccess`).
    static func render(input: Input, output: URL, backend: RenderBackend, features: [String] = []) -> [String] {
        ["--backend=\(backend.rawValue)", "--export-format=binstl"]
            + features.map { "--enable=\($0)" }
            + ["-o", output.path(percentEncoded: false), input.argument]
    }

    /// Renders `input` with the set `setName` of the parameter-set file
    /// `setFile` applied, to `output` as `exportFormat` (OpenSCAD's
    /// `--export-format`), with `backend` and `features` as `render` takes
    /// them: one file of a batch, as `Tools/scad-batch` renders it.
    static func export(input: Input, setFile: URL, setName: String, output: URL, exportFormat: String,
                       backend: RenderBackend, features: [String] = []) -> [String] {
        ["--backend=\(backend.rawValue)", "--export-format=\(exportFormat)"]
            + features.map { "--enable=\($0)" }
            + ["-p", setFile.path(percentEncoded: false), "-P", setName,
               "-o", output.path(percentEncoded: false), input.argument]
    }

    /// Where OpenSCAD reads the model.
    enum Input: Equatable {
        /// A file, whose own folder its relative paths start from.
        case file(URL)
        /// Standard input (`-`), its relative paths starting from OpenSCAD's
        /// working folder; its messages name it `<stdin>`.
        case standardInput

        var argument: String {
            switch self {
            case .file(let url): url.path(percentEncoded: false)
            case .standardInput: "-"
            }
        }
    }
}
