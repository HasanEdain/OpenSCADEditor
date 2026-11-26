import Foundation

/// The command lines the app passes to OpenSCAD. Paths are absolute, so the
/// result doesn't depend on the working directory.
nonisolated enum OpenSCADArguments {

    static func version() -> [String] {
        ["--version"]
    }

    /// Renders `input` to an ASCII STL at `output` with `backend`.
    static func render(input: URL, output: URL, backend: RenderBackend) -> [String] {
        [
            "--backend=\(backend.rawValue)",
            "--export-format=asciistl",
            "-o", output.path(percentEncoded: false),
            input.path(percentEncoded: false),
        ]
    }
}
