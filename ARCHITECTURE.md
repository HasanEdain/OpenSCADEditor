# SCADEditor — Architecture

Nothing is built yet beyond the Xcode app template. Engineering rules that bind
future code are in `ENGINEERING_LOCAL.md`.

## Planned

- **Document editing** — Tool: SwiftUI document APIs and the AppKit text system (TextKit 2). Leaves: `spike-editor-native`, `editor-document`, `first-launch-examples`.
- **Parsing and scope resolution** — Tool: in-repo code. Leaves: `parser`.
- **Language features** (coloring, presentation mode, folding, pairing, completion) — Tool: in-repo code. Leaves: `syntax-coloring`, `teaching-presentation`, `folding-pairing`, `autofill`.
- **Refactoring and scope warnings** — Tool: in-repo code. Leaves: `refactor-rename`, `scope-shadow-detect`, `refactor-extract`, `refactor-inline`, `refactor-cross-file`.
- **Rendering** — Tool: OpenSCAD, the user's own install, through its command-line tool. Leaves: `spike-render-cli`, `openscad-locate`, `render-pipeline`.
- **OpenSCAD version compatibility** — Tool: in-repo code; reports are JSON files submitted as GitHub pull requests and rendered into a table. Leaves: `compat-predict`, `compat-report`, `compat-submit`, `compat-table`, `openscad-version-compat`.
- **Mesh viewing** — Tool: RealityKit. Leaves: `mesh-viewer`.
- **Error markers and customizer controls** — Tool: in-repo code. Leaves: `error-markers`, `customizer-controls`.
- **Native preview and render diff** — Tool: ~Packages/MeshBooleanKit (built in `~Programming/3DBooleanRender`). Leaves: `engine-adopt`, `preview-evaluate`, `preview-boundary-coloring`, `preview-view`, `preview-diff`.
- **App settings** — Tool: `UserDefaults`. Leaves: `preview-setting`.
