# SCADEditor — Architecture

Nothing is built yet beyond the Xcode app template. Engineering rules that bind
future code are in `ENGINEERING_LOCAL.md`.

## Planned

- **Document editing** — Tool: SwiftUI document APIs and the AppKit text system (TextKit 2). Leaves: `spike-editor-native`, `editor-document`, `first-launch-examples`.
- **Parsing and scope resolution** — Tool: in-repo code. Leaves: `parser`.
- **Language features** (coloring, presentation mode, folding, pairing, completion) — Tool: in-repo code. Leaves: `syntax-coloring`, `teaching-presentation`, `folding-pairing`, `autofill`.
- **Refactoring and scope warnings** — Tool: in-repo code. Leaves: `refactor-rename`, `scope-shadow-detect`, `refactor-extract`, `refactor-inline`, `refactor-cross-file`.
- **Rendering** — Tool: OpenSCAD, through its command-line tool or its WebAssembly build in `WKWebView`. Leaves: `spike-render-cli`, `spike-render-wasm`, `decide-render-engine`, `openscad-locate`, `render-pipeline`.
- **Mesh viewing** — Tool: RealityKit. Leaves: `mesh-viewer`.
- **Error markers and customizer controls** — Tool: in-repo code. Leaves: `error-markers`, `customizer-controls`.
- **Native preview and render diff** — Tool: the geometry engine package from `~Programming/3DBooleanRender`, moved to `~Packages`. Leaves: `engine-adopt`, `preview-evaluate`, `preview-boundary-coloring`, `preview-view`, `preview-diff`, `decide-preview-setting-storage`, `preview-setting`.
