# SCADEditor — Architecture

A macOS-only app, sandboxed, with a Swift Testing target (`SCADEditorTests`)
hosted in it. Engineering rules that bind future code are in
`ENGINEERING_LOCAL.md`.

## Source text (`SCADEditor/Language/`)

- **`SourceText`**: a file's text with the conversions between UTF-8 offsets
  (**`SourceOffset`**, the parser's unit), UTF-16 offsets (TextKit's
  `NSRange`) and **`SourcePosition`** (line and column from 1; the column
  counts Unicode scalars). Each line's start is cached in both units at
  `init`; a conversion is a binary search and a walk within the line. An
  offset inside a multi-byte character, or between the halves of a surrogate
  pair, converts to `nil`. **`SourceRange`** is half-open and can't run
  backwards.
- A line ends at `\n`, and a `\r` before it belongs to the line ending; a
  lone `\r` is ordinary text. Checked against OpenSCAD 2026.10.31: an error
  after a lone `\r` is reported on the same line, after `\r\n` on the next.

## Running OpenSCAD (`SCADEditor/OpenSCAD/`)

- **`OpenSCADInstall`**: the located `.app` bundle, its executable
  (`Contents/MacOS/OpenSCAD`), and whether it is quarantined (the
  `com.apple.quarantine` attribute on the bundle or the executable).
- **`OpenSCADBookmarkStore`**: the located bundle as a read-only
  security-scoped bookmark in `UserDefaults` key `openscadBookmark.v1`; a stale
  bookmark is rewritten, an unresolvable one logged and read as none.
- **`OpenSCADVersion`**: the `yyyy.mm.dd` in `--version` output, and whether it
  is the required 2026.10.31.
- **`OpenSCADArguments`**: the command lines, with absolute paths: `--version`,
  and a render to ASCII STL with `--backend=manifold` or `cgal`
  (**`RenderBackend`**).
- **`ProcessRunner`**: runs a child process, reading stdout and stderr together
  while it runs; past its timeout (120 s) or on cancellation it sends SIGTERM,
  then SIGKILL after 2 s, and reports no exit code. A launch failure throws.
  The child inherits the app's sandbox. Returns a **`ProcessResult`**.
- Logged under subsystem `com.npcdevelopment.scadeditor`, categories
  `process` and `openscad`.

## The render spike (`SCADEditor/Spike/`)

The window `ContentView` shows for now: locate OpenSCAD, then render a chosen
file (a single-file grant) or every `.scad` in a chosen folder (a folder
grant) with both backends, timing each. Findings are logged (category `spike`)
and appended to `Application Support/Spike/RenderCLI.txt` in the container.
Results: `Spikes/RenderCLI.md`.

## Planned

- **Document editing** — Tool: SwiftUI document APIs and the AppKit text system (TextKit 2). Leaves: `spike-editor-native`, `editor-document`, `first-launch-examples`.
- **Parsing and scope resolution** — Tool: in-repo code, in the app target. Leaves: `parser-lexer`, `parser-syntax-tree`, `parser-expressions`, `parser-statements`, `parser-errors`, `fixture-run-method`, `scope-resolution`, `evaluate-values`.
- **Language features** (coloring, presentation mode, folding, pairing, completion) — Tool: in-repo code. Leaves: `syntax-coloring`, `teaching-presentation`, `folding-pairing`, `autofill`.
- **Refactoring and scope warnings** — Tool: in-repo code. Leaves: `refactor-rename`, `scope-shadow-detect`, `refactor-extract`, `refactor-inline`, `refactor-cross-file`.
- **Rendering** — Tool: OpenSCAD, the user's own install, through its command-line tool. Leaves: `openscad-locate`, `confirm-app-review-openscad`, `render-pipeline`.
- **OpenSCAD version compatibility** — Tool: in-repo code; reports are JSON files submitted as GitHub pull requests and rendered into a table. Leaves: `compat-predict`, `compat-report`, `compat-submit`, `compat-table`, `openscad-version-compat`.
- **Mesh viewing** — Tool: RealityKit. Leaves: `mesh-viewer`.
- **Error markers and customizer controls** — Tool: in-repo code. Leaves: `error-markers`, `customizer-controls`.
- **Native preview and render diff** — Tool: ~Packages/MeshBooleanKit (built in `~Programming/3DBooleanRender`). Leaves: `engine-adopt`, `preview-evaluate`, `preview-boundary-coloring`, `preview-view`, `preview-diff`.
- **App settings** — Tool: `UserDefaults`. Leaves: `preview-setting`.
