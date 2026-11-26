# SCADEditor Plan

A native macOS editor and viewer for OpenSCAD: rich editing for teaching, and an
open-source portfolio piece. The author drives it, writing `.scad` by hand.

## Milestone — Foundations decided

**Done when:** release intent, licence, render engine, editor engine, and parser are
settled and recorded in their homes (README, ARCHITECTURE, ENGINEERING_LOCAL).
**Status:** open.

Done so far: release intent decided, App Store and open source
(`decide-release-intent`, `800236c`); native editor (`decide-editor-engine`,
`800236c`); in-house parser (`decide-parser`, `800236c`); first refactorings
chosen (`decide-refactorings`, `800236c`).

- [ ] `spike-render-cli` — render a real classroom `.scad` file through the `openscad` command-line tool from a sandboxed app, both user-installed (located by the user through an open panel) and bundled as a helper. Record whether each works, and render time per backend (CGAL, Manifold).
- [ ] `spike-render-wasm` — render the same file with OpenSCAD's WebAssembly build inside a `WKWebView`. Record whether it works sandboxed, and its render time.
- [ ] `decide-render-engine` — command-line tool (installed or bundled) vs WebAssembly, from the two spikes.
- [ ] `decide-licence` — our code's licence (e.g. MIT vs GPL), given whether we distribute OpenSCAD.
- [ ] `spike-editor-native` — TextKit 2 `NSTextView` on the classroom file: coloring, bracket pairing, and folding. Confirm the APIs with `DocumentationSearch` first.

## Milestone — Editor

**Done when:** a `.scad` file opens with syntax coloring, folding and pairing,
completion, and the refactorings, each covered by tests. **Status:** open.

- [ ] `parser` — the in-house parser with scope resolution (lexical scopes, last assignment wins within a scope, `$` variables scoped by call), tested on real files.
- [ ] `editor-document` — document-based app that opens, edits, and saves `.scad` files in a native text view.
- [ ] `first-launch-examples` — the first launch opens a document of example models, with comments linking to the OpenSCAD cheat sheet and other resources.
- [ ] `syntax-coloring` — coloring driven by the parser, with named theme colors.
- [ ] `teaching-presentation` — a projector-friendly theme and a large-font presentation mode for classes.
- [ ] `folding-pairing` — fold ranges and bracket pairing from the parse tree.
- [ ] `autofill` — scope-aware completion of user symbols and OpenSCAD built-ins.
- [ ] `refactor-rename` — rename a binding and only the references that resolve to it, within one file, leaving same-named bindings in other scopes untouched.
- [ ] `scope-shadow-detect` — flag where a name's meaning changes: a parameter or inner assignment shadowing an outer one, or a later assignment overriding an earlier one in the same scope. Offer to rename one binding apart.
- [ ] `refactor-extract` — extract a selection into a new module or function, passing its free variables as parameters.
- [ ] `refactor-inline` — inline a variable at its references, refusing where scope would change the meaning.
- [ ] `refactor-cross-file` — extend rename and shadow detection across `use` and `include`.

## Milestone — Render and view

**Done when:** editing re-renders the model, errors land on their lines, and
customizer parameters have native controls. **Status:** open.

- [ ] `openscad-locate` — a Render button; the first press asks where OpenSCAD is installed (remembered across launches) or links to its download. The editor stays fully usable without it.
- [ ] `render-pipeline` — async, cancellable renders through the chosen engine; every failure is logged and reported.
- [ ] `mesh-viewer` — import the rendered mesh and display it with drag-to-orbit and zoom buttons. Check Spru's `Mesh+RenderData.swift` first.
- [ ] `error-markers` — parse OpenSCAD's error output into inline markers on their lines.
- [ ] `customizer-controls` — native controls from `// [min:max:step]` annotations, offering only values OpenSCAD will honour.

## Milestone — Native preview

**Done when:** the supported subset of OpenSCAD previews natively without
OpenSCAD installed, unsupported code is colored and traceable to its cause, and
the preview can be diffed against OpenSCAD's render. Export stays with OpenSCAD.
**Status:** open.

- [ ] `engine-adopt` — once the engine works in its harness (the *Boolean engine* milestone in `~Programming/3DBooleanRender/PLAN.md`, which tracks all engine work), move `MeshBooleanKit` from `~Programming/3DBooleanRender/Packages` to `~Packages` as its own repo, and depend on it by branch. The harness then repoints to it (`repoint-to-packages` there).
- [ ] `preview-evaluate` — evaluate the parse tree to the engine's `CSGTreeV1`; unsupported nodes are reported with the source range of the operation that caused them.
- [ ] `preview-boundary-coloring` — color every unsupported subtree, each linked to the line of its causing operation.
- [ ] `preview-view` — show the native preview in the mesh viewer.
- [ ] `preview-diff` — compare the native preview with OpenSCAD's render: images from fixed views, plus the volume of the geometric difference.
- [ ] `decide-preview-setting-storage` — where a document's "use local rendering" setting lives (a magic comment in the file, an extended attribute, or app-side storage), and its default.
- [ ] `preview-setting` — the per-document "use local rendering" setting; when off, the document skips native preview and its coloring.
