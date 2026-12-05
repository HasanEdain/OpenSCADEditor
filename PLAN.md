# SCADEditor Plan

A native macOS editor and viewer for OpenSCAD: rich editing for teaching, and an
open-source portfolio piece. The author drives it, writing `.scad` by hand.

Earlier folds: 86

## Milestone — Foundations decided — met: release intent, licence, render engine, editor engine and parser settled and recorded.

## Milestone — Editor — met: a `.scad` file opens with syntax coloring, folding and pairing, completion, and the refactorings, each covered by tests.

## Milestone — Render and view

**Done when:** editing re-renders the model, errors land on their lines, and
customizer parameters have native controls, and every variant of a file
exports to its own named file in one batch. **Status:** open.

Done so far: Render (toolbar, Model › Render, F6) finds and checks OpenSCAD, a sheet saying why when it can't, the choice kept across launches and shown in Settings (`openscad-locate`, `840ac8e`); Render renders the editor's current text, unsaved, through OpenSCAD, with Stop and a status line (`render-pipeline`, `863c191`); MeshViewKit's first milestone, the shared public model view (`meshviewkit-1`, `f48e82d`); [feature] the last render's mesh beside the editor, kept out of date through a failed render (`mesh-viewer`, `9219f7c`); [feature] MeshViewKit's axes, grid and ruler in the model view, white and on by default (`meshviewkit-axes-milestone`, `782a496`); [feature] the axes and grid each shown or hidden and colored in Settings › Editor › Model View (`model-axes`, `05e4351`); MeshViewKit's report of when a new mesh is first on screen (`meshviewkit-shown-milestone`, `518e403`); the status line says how long after OpenSCAD the model was on screen, each step logged (`render-timing`, `877e1ad`); renders read as binary STL, 430 ms to 10 for an 11,180-triangle model (`render-binary-stl`, `f93348a`); a render and its read run off the main actor (`render-read-off-main`, `2dbd7ae`); RealityKit warmed up as a window opens, the first render's model on screen 0.1 s after OpenSCAD rather than 0.5 (`model-view-warmup`, `5766e40`); MeshViewKit's faster ASCII reader, and its Release build again (`meshviewkit-ascii-speed-milestone`, `952ad2d`); facet settings against render time measured on the owner's models, recorded in `Spikes/FnSpeed.md` (`spike-fn-speed`, `7814a17`); [feature] the README advises `$fa = 6; $fs = 0.5;` for working renders, finer for a final print, and where slowness really comes from (`decide-fn-practice`, `7efb4fb`); MeshViewKit's pinch to zoom, a host's opt-in (`meshviewkit-pinch-milestone`, `56e2c5b`); [feature] a trackpad pinch zooms the model view, beside the zoom buttons, checked by hand in the app (`model-pinch`, `29dbfa0`); MeshViewKit's panning, a host's opt-in (`meshviewkit-pan-milestone`, `2b698de`); [feature] a two-finger drag slides the model view, Home and Fit centre it again, checked by hand in the app with the editor still scrolling (`model-pan`, `6efaa94`); [feature] renders show beside or below the editor, chosen in every window's toolbar and in Settings, the editor keeping its scroll, selection and folds through a change (`model-view-below`, `2e61fad`).

- [ ] `model-view-window` — a third choice, Window: one shared Render window, titled with the file it shows, takes every file's render, the last render replacing the one before (render A, switch to B, render, and B replaces A), keeping the view's angle and zoom. A render opens it if it is closed. When the last file's render fails or comes out empty, it shows that, with no model, until that file renders.
- [ ] `window-frames` — every editor window keeps its size and place. A file reopened returns to its own last frame, kept per file (a capped number of recent files) in the app's key-value storage; one saved on a display no longer attached opens as a new window does. A window with no saved frame (a new document, a file never opened here) takes the foremost editor window's size, one title bar down and right of it; where that would leave the screen's usable area, it starts again at the top-left at the same size; when the foremost window fills the screen, the new one takes its size and place, in front. With no editor window open, it takes the last-closed editor window's size and place. The placement rule is a pure function of frames and screens, unit tested; checked by hand.
- [ ] `reopen-documents` — at launch the app reopens the files that were open at quit, each in its saved frame (`window-frames`), whatever macOS's "Close windows when quitting an application" says; a file moved or deleted since is skipped, and the app says which; with nothing to reopen, the Open panel shows as now. First confirm how a sandboxed app may open a file again at the next launch (Open Recent's own access, or an app-scoped bookmark, which needs its entitlement), and record it in `ENGINEERING_LOCAL.md` beside the folder-grant rule.
- [ ] `decide-render-window-launch` — after living with it: whether a Render window open at quit appears at launch even when no editor window opens (the Open panel cancelled), or, as now, waits for the first editor window. Decided after `reopen-documents`, which changes when an editor window exists at launch.
- [ ] `window-tabs` — macOS's native window tabs on editor windows (Window › Merge All Windows, View › Show Tab Bar, System Settings' "Prefer tabs when opening documents"): checked by hand and described in the README; a file opened into a tab takes its group's frame, not its own saved one (`window-frames`).
- [ ] `decide-repeated-warnings` — how the editor shows a warning OpenSCAD repeats each time code runs (a warning inside a 100-step loop prints 100 times): each distinct message once per line, every occurrence, or a count. The evaluator keeps every occurrence; this decides only the display.
- [ ] `error-markers` — parse OpenSCAD's error output into markers on their lines (`line-markers`).
- [ ] `customizer-controls` — native controls from `// [min:step:max]` annotations, offering only values OpenSCAD will honour. A whole drag or choice is one undo step.
- [ ] `decide-experimental-features` — whether and how a render can use OpenSCAD's experimental features (`import-function`, `object-function` and the rest), which the owner's own models use (Kitchen reads its JSON with `import()` and renders empty without them, `Spikes/FnSpeed.md`): a setting, a choice kept per document, or turning on the ones a file is seen to use. It loosens the rule that the app targets a plain OpenSCAD, so what it settles goes into `ENGINEERING_LOCAL.md`.
- [ ] `spike-batch-cli` — on OpenSCAD 2026.10.31, with a real file: `-p <sets.json> -P <name>` renders one named set from a file of several; how the export format is chosen (`-o`'s extension, `--export-format`, and what the GUI does); and what a script on stock macOS can use to list a set file's names (`plutil`, JavaScript for Automation). Record the results.
- [ ] `decide-batch-output` — how a set name becomes a file name (characters such as `/` in `1/8in`, two names that collide), informed by `spike-batch-cli`.
- [ ] `batch-script` — a plain-text script that takes a `.scad` file and OpenSCAD's own parameter-set file (one set or many; no format of ours) and renders every set to its own file in an output folder, named per `decide-batch-output`. A repeatable format option chooses the outputs, STL by default; `--format stl --format 3mf` writes both for every set. A list-only mode prints the file names it would write without running OpenSCAD. Runs a capped number of jobs at once; a failed set is reported without stopping the rest; names that would collide or escape the folder are rejected before anything runs. Tested against real fixtures through the pinned OpenSCAD.
- [ ] `batch-export` — the app's batch command: write the chosen variants as a parameter-set file, then render each set through `render-pipeline` with the same naming as `batch-script`, a capped number at once; one failed set is reported without stopping the rest. Unit tests run the script's list-only mode and the app's naming on the same set files, formats, and awkward names, and require identical file names.
- [ ] `batch-script-install` — an app command that copies `batch-script`, shipped as text in the app, to a folder the user chooses, with instructions to `chmod +x` it.
- [ ] `compat-predict` — compare an installed OpenSCAD's features (options, error format, backends) with 2026.10.31's, and guess whether it should work.
- [ ] `compat-report` — run the fixtures through the installed OpenSCAD and save a compatibility report: a versioned JSON file (`schemaVersion`) of per-fixture results against the expected ones. It carries no personal data (no paths).
- [ ] `compat-submit` — a report is submitted as a pull request adding its file to `Compatibility/` in the repo; contributor instructions explain how, and the app points to them.
- [ ] `compat-table` — render every merged report into a compatibility table (OpenSCAD version × feature area, pass/fail), regenerated whenever a report lands.
- [ ] `openscad-version-compat` — accept every version the merged reports show passing (a list built into the app at build time), and offer predicted-compatible versions with a warning and a prompt to run the report.

## Milestone — Native preview

**Done when:** the supported subset of OpenSCAD previews natively without
OpenSCAD installed, unsupported code is colored and traceable to its cause, and
the preview can be diffed against OpenSCAD's render. Export stays with OpenSCAD.
**Status:** open.

- [ ] `engine-adopt` — once the engine works in its harness (the *Boolean engine* milestone in `~Programming/3DBooleanRender/PLAN.md`, which tracks all engine work), move `MeshBooleanKit` from `~Programming/3DBooleanRender/Packages` to `~Packages` as its own repo, and depend on it by branch. The harness then repoints to it (`repoint-to-packages` there).
- [ ] `preview-evaluate` — evaluate the parse tree to the engine's `CSGTreeV1`; unsupported nodes are reported with the source range of the operation that caused them.
- [ ] `evaluate-module-warnings` — OpenSCAD's warnings about built-in modules' arguments (such as `Unable to convert translate(undef) parameter to a vec3 or vec2 of numbers`), on its lines, from the argument reading `preview-evaluate` builds; checked by the fixture-run method.
- [ ] `preview-boundary-coloring` — color every unsupported subtree, each linked to the line of its causing operation.
- [ ] `preview-view` — show the native preview in the mesh viewer.
- [ ] `preview-diff` — compare the native preview with OpenSCAD's render: images from fixed views, plus the volume of the geometric difference.
- [ ] `preview-setting` — one app-wide "use local rendering" toggle at the top of the editor, on by default, stored in the app's key-value storage. When off, documents skip native preview and its coloring.

## Milestone — App Store readiness

**Done when:** the README reads for the public, the About window is in place, and an installed release build
passes every check below that only an installed copy can show. **Status:** open.

- [ ] `readme-public` — make the README more public facing.
- [ ] `about-window` — SCADEditor › About SCADEditor names the MIT licence and links to the source on GitHub, as the README says; the link opens in the browser.
- [ ] `app-shortcuts-check` — with a release build in /Applications, SCADEditor is listed in System Settings › Keyboard › Keyboard Shortcuts… › App Shortcuts; a key given there to Refactor › Inline (by its title alone) shows in the menu, works, and shows in Settings › Shortcuts on switching back; removing it restores ⌥⌘I.

## Milestone — Lessons

**Done when:** the first launch opens lessons that build a parametric storage system the reader wants to make, each lesson opens as the reader's own copy, and every cheat-sheet entry outside the exclusions is used in a lesson. It doesn't gate a release. **Status:** open.

- [ ] `teaching-presentation` — a projector-friendly theme, with a theme picker in Settings (Standard, Presentation) beside the color wells, and a large-font presentation mode for classes. Settled here, once most of the editor, the render and the native preview exist, so what a class needs to see is known.
- [ ] `decide-lesson-options` — lesson planning: which tools the lessons highlight and the task each fits, which settles the open options (what hanging hangs from, what the grid layout is, where a honeycomb of hex bins goes), and the cheat-sheet entries left out, as few as possible.
- [ ] `lesson-models` — the lessons as files, building one parametric storage system up from `cube([80, 60, 30]);`, each feature entering where the build needs it; lesson 0 is the finished model with presets. Options: shape (rectangle, rounded rectangle, hexagon, regular polygon, round); layout (flat, stacking, hanging, grid); compartments (none, even grid, uneven ratios, radial); walls (straight or tapered, sharp or rounded); lid (snug or loose lip; plain, hexagon pattern, engraved name); pull (turned, twisted, polyhedral gem, finger notch); every part laid out flat for printing, with `assert`, `echo`, modifiers and customizer sections. A folder per part (`Basics/`, then the build), each numbered from `01`; a lesson `use`s every earlier file whose modules it calls (`use` isn't transitive). Basics and the early build stay inside the native preview's subset; later options may use `hull`, `offset`, `minkowski` or `text` and say they render through OpenSCAD. Every cheat-sheet entry outside the exclusions appears in a lesson, traced in a table. Each lesson is a CC0 fixture in `Fixtures/Lessons/`, checked against `Golden/` with no messages. The lesson list is approved before the files are written.
- [ ] `lessons-document` — `Lessons.md`: a section per lesson explaining its new idea and linking to the cheat sheet; the customizer lesson points at the app's own parameter panel; the advice on facets from the README (`$fa = 6; $fs = 0.5;` while working, where slowness comes from) appears where the lessons first make a curve.
- [ ] `spike-markdown-blocks` — confirm on a real lessons document that Foundation's full-syntax Markdown parse keeps its blocks (headings, paragraphs, code blocks, lists) as presentation intents a native view can draw; record it in `Spikes/`.
- [ ] `lessons-window` — a read-only window drawing the lessons Markdown with the block renderer `spike-markdown-blocks` confirms. Each lesson has an Open button: it asks where to put your copy, copies the lessons there and opens that lesson's copy, so every `use` resolves; the lessons shipped in the app are never written.
- [ ] `help-menu` — the lessons window opens on the first launch only (a versioned key in the app's key-value storage); Help › Open Lessons reopens it; Help › OpenSCAD Cheat Sheet opens openscad.org/cheatsheet in the browser.

## Milestone — Version 2

**Done when:** jumping to a definition and refactoring reach across files, and each exploration below is decided, and what it decides is built or recorded as not wanted. Not part of the first release. **Status:** open.

- [ ] `decide-cross-file-jump` — decide, before building the jump: whether a jump into another file opens an ordinary, editable document window (saving only when macOS allows: library folders come back through read-only bookmarks after a relaunch, so measure first whether `openDocument(at:)` on such a file opens read-only or fails at Save) or always a read-only one; whether Go Back (⌃⌘←) is one history across windows, bringing the original forward, or each window's own; and whether ⌘-click on the path in `use <…>` or `include <…>` opens that file too.
- [ ] `jump-to-definition-cross-file` — a name defined in a `use`d or `include`d file opens that file at its definition, through the folders already granted (asking for one per `library-access-prompt` if needed), resolved as scope resolution resolves it.
- [ ] `refactor-cross-file` — extend rename and shadow detection across `use` and `include`. A rename across files is one undo step in each file it changes.
- [ ] `explore-proportional-fonts` — whether the editor should offer proportional fonts: their glyphs differ in width, so the column guide and alignment, measured in digit widths, no longer line up (cues no longer change the face, so bold and italic widths no longer matter). Explore what other editors do and what a proportional font would need (the guide by a measured width); until then, the font setting offers monospaced families.
