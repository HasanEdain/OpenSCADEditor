# SCADEditor Plan

A native macOS editor and viewer for OpenSCAD: rich editing for teaching, and an
open-source portfolio piece. The author drives it, writing `.scad` by hand.

Earlier folds: 8

## Milestone — Foundations decided — met: release intent, licence, render engine, editor engine and parser settled and recorded.

## Milestone — Editor

**Done when:** a `.scad` file opens with syntax coloring, folding and pairing,
completion, and the refactorings, each covered by tests. **Status:** open.

Done so far: value-only fixtures check themselves with `assert()`
(`decide-value-fixture-answers`, `1d66e7e`); geometry fixtures take OpenSCAD's
`.csg` and `.stl` from `Golden/` (`decide-geometry-answers`, `0475901`); expected
warnings and errors are marked `// expect:` on their line (`decide-message-answers`, `b0bb80c`); name resolution is an optional
expectation on the shared fixture-run method (`decide-name-answers`, `7a9669d`); OpenSCAD
exports its customizer reading as JSON, `Spikes/CustomizerExport.md`
(`spike-customizer-export`, `a49c6ae`); customizer fixtures take that
export from `Golden/` (`decide-expected-results`, `160d3fc`); the 115 fixture
files in `FIXTURES.md` written, with their answers (`author-fixtures`, `0708309`); app-hosted tests can run `golden.sh`,
answers into the container, `Spikes/GoldenInTests.md` (`spike-golden-in-tests`, `1108cdb`); source text and
its positions (`parser-source-text`, `bb5c2d0`); lossless tokens (`parser-lexer`, `a541841`); the
generic lossless tree (`parser-syntax-tree`, `658c581`); expressions
(`parser-expressions`, `0f8535a`); statements and comprehensions
(`parser-statements`, `7b5a999`); errors on OpenSCAD's lines (`parser-errors`, `cb96687`); the shared
fixture-run method (`fixture-run-method`, `403b95f`); names resolved as OpenSCAD
resolves them (`scope-bindings`, `c249cb6`); OpenSCAD's warnings about names, on its lines
(`scope-warnings`, `58fd90f`); expressions evaluated to OpenSCAD's values, with every
pure built-in and the top-level asserts checked (`evaluate-expressions`, `d592982`); statements
run as OpenSCAD runs them, so every assert is checked (`evaluate-statements`, `aa392c0`); evaluation's
warnings in OpenSCAD's words, on its lines (`evaluate-warnings`, `315c879`); a TextKit 2 editor driven by the
parser, whose rendering attributes don't redraw by themselves, `Spikes/EditorNative.md`
(`spike-editor-native`, `ca0a6e3`); colors shown as text-storage attributes on the lines in
view (`decide-coloring-mechanism`, `25c9c29`); the parser checked against
BOSL2, BOSL, NopSCADlib and MCAD at pinned commits (`library-parse-check`, `cf597e1`); files a model uses read through
folders granted on demand (`decide-file-access`, `f8cc5a0`); a use/include's file found as OpenSCAD
finds it, with the folder whose grant covers it (`library-search`, `90fe558`); every name and message knows its file
(`source-files`, `1ccd840`); names resolved across `use` and `include`, with OpenSCAD's
messages about missing files and cross-file overwrites (`scope-across-files`, `abc13da`); a BOSL2 include
resolves without false warnings, its warnings found in 23 ms instead of 277 (`scope-library-fixes`, `5735195`); library files parsed once and used
files' resolutions reused while unchanged, a warm BOSL2 include resolving in 85 ms instead of 358 (`library-cache`, `316d41b`); evaluation across `use`
and `include`, a BOSL2 model running without messages as in OpenSCAD (`evaluate-libraries`, `1555f63`); [feature] `.scad` files open,
edit and save exactly in a native document window, undoing through the document (`editor-document`, `2cefb24`); each open document analysed
off the main thread after edits, the latest text only (`editor-analysis`, `90d51f9`); [feature] a column
guide set in Settings, code past it tinted (`column-guide`, `8331fe4`); messages shown at the end of their lines, or wrapped
under them when they don't fit (`line-markers`, `74e5b21`); [feature] syntax errors, scope warnings and evaluation
messages shown on their lines while typing (`editor-diagnostics`, `4bf82dd`); [feature] a file a model can't read
offers Grant access… on its line, and Settings lists granted folders (`library-access-prompt`, `0677d53`); [feature] what each
`echo` prints shown on its line, checked against OpenSCAD's own log (`echo-markers`, `b5c55e0`); the analysis's constant costs cut, `gears.scad`
150 ms to 60 in Release, timed by `Tools/analysis-bench.sh` (`analysis-speed`, `2192064`); live tokens kept current off the main thread,
0.8 ms a keystroke on `gears.scad` (`live-tokens`, `513cf08`); [feature] a statement being typed
isn't flagged until it is closed, and a fixed line's mark goes at once (`settled-messages`, `49bb1b5`); [feature] code
colored as it is typed, each style with a cue besides color (`syntax-coloring`, `5f9fb8c`); a token too long for any line is
shown past the guide like any code (`decide-long-tokens`, `d832b37`); [feature] code past the guide dimmed in its own
colors, by a Settings slider, instead of a background wash (`column-guide-tuning`, `f729e25`); [feature] each syntax color chosen in Settings, light and dark, a hard-to-read one flagged (`editor-themes`, `34eba83`); [feature] the standard find bar, with Find and Replace in the Edit menu, a Replace All one undo step (`find-bar`, `db3e10b`); [feature] brackets and quotes closed as they are typed, a selection wrapped, each one undo step (`bracket-auto-close`, `1645b8d`); fold lines hide by skipping paragraphs in 3 ms on `gears.scad`, and an `NSRulerView` gutter keeps TextKit 2, `Spikes/FoldGutter.md` (`spike-fold-gutter`, `4b54b59`); a gutter beside the text, sized from the font, finding the lines in view (`editor-gutter`, `d81a15b`); [feature] blocks, lists and block comments fold from the gutter and the View menu, a lone closer with them, Fold All on `gears.scad` in 12 ms (`folding`, `9cc51db`); [feature] statements spanning lines fold too, a function's expression or a module without braces (`fold-statements`, `9ced106`); a find bar of our own (`NSTextFinder` with a client handing it the whole text) reaches folded lines and opens only the folds holding the match, `Spikes/FindInFolds.md` (`spike-find-in-folds`, `9f793e7`); [feature] Find reaches folded text, as you type and by Find Next, opening only the fold holding the match, while Find All opens none (`find-in-folds`, `be4d7ce`); [feature] line numbers in the gutter, the caret's brighter, folded lines skipped, a click or drag on them selecting whole lines, a folded block's its whole block (`line-numbers`, `dfe48b4`); the names visible at any place, each with the definition a use there would mean, kept from scope resolution (`scope-at-position`, `bb08ccf`); what can be written at the caret, and the name typed so far, from the live tokens (`completion-context`, `8085ab3`); every built-in's leading arguments, vector forms included, checked by running OpenSCAD (`builtin-signatures`, `1691068`); [feature] a completion list below the caret, the names in scope for what can go there, yours first, each with its kind and where it is defined (`completion-list`, `f96cdc6`); [feature] completing a module or function writes its call, its arguments placeholders to fill with Tab, `cube([x, y, z])` (`completion-placeholders`, `c32a32a`); [feature] a toolbar menu of the file's definitions, the one the caret is in as its title, ⌃6 opening it at the caret (`symbol-menu`, `fb95249`); [feature] ⌘-click or ⌃⌘J jumps to a name's definition, a note saying where a library's or built-in name comes from, Go Back (⌃⌘←) returning (`jump-to-definition`, `fcdd7d2`); [feature] Refactor › Rename… (⌃⌘R, or right-clicking a name) renames a definition and only the uses that mean it, refusing a name that would change the file's meaning, one undo step that restores the selection (`refactor-rename`, `47b650c`); scrolling up a long file reaches the top in even steps, coloring a screen above and below the view (`color-ahead`, `d995a83`); variable shadows counted in real code: the owner's 216 nearly all parameters, the libraries' mostly a new value made from the old, `Spikes/ShadowCount.md` (`spike-shadow-count`, `9a4b069`); [feature] a quiet note where a variable hides an outer one, saying what it hides and where, with Rename…, none where its value is made from the name it hides (`scope-shadow-detect`, `32e22a7`); [feature] OpenSCAD's overwrite warning offers Rename…, renaming the earlier assignments and the uses up to it apart so they keep their value, saying which lines change before it applies (`overwrite-rename-apart`, `4b5cc65`); a selection extracted into a top-level module or function, its unseen variables passed by name, constant ones defaulted, proven to keep the file's meaning (`refactor-extract`, `de062a5`); [feature] Refactor › Extract… (⌥⌘E, or right-clicking a selection) turns whole statements into a module or an expression into a function, asking its name and saying why when it can't, one undo step (`extract-editor`, `513d5ba`); extracts checked against OpenSCAD's flattened CSG on the knob, which caught several of a difference()'s children merging into one, now refused (`extract-csg-check`, `401f3da`); a variable inlined at its uses, parenthesized only where precedence needs it, proven to keep the file's meaning (`refactor-inline`, `134c382`); [feature] Refactor › Inline (⌥⌘I, or right-clicking a variable) puts a variable's value in place of its uses at once, a note at the caret saying why when it can't, one undo step (`inline-editor`, `c6911e0`); inlines checked against OpenSCAD's flattened CSG on the target and five of the knob's variables (`inline-csg-check`, `370804a`); Refactor › Rename Symbol…, apart from File › Rename… for App Shortcuts (`rename-symbol-title`, `a7357b5`); Edit › Complete (⌥Esc), a menu item App Shortcuts can rebind (`complete-menu-item`, `fc02553`); [feature] Settings › Shortcuts lists every command's key as the menus have it, with how to change it in System Settings (`shortcut-settings`, `3228496`).

The refactoring leaves below share a before-and-after test case:
`Fixtures/Refactoring/RenameCase.scad`, a knob written for this repository.

- [ ] `fix-duplicate-save` — an untitled duplicate (File › Duplicate) can't be saved until it is edited: Save is gray and ⌘S does nothing, since the `Document` API counts unsaved changes by undo steps and an untouched copy has none; and the title-bar popover's Where is gray. Find what the document API offers (`DocumentCreationContext` may tell a duplicate from a new document) so a duplicate is savable and movable without a made-up edit; failing that, a visible Save As… command. Test Duplicate, Save, Save As and the popover. Until then, edit the copy once, or close it, to save it.
- [ ] `live-resize-drawing` — cleanup: while the window is being made larger, the newly exposed area stays empty until the resize ends, then draws quickly. Survey how a few text editors (Xcode, TextEdit, BBEdit, Nova) draw during a live resize and do as they do; measure first whether the wait is ours (layout, coloring and markers after each frame change) or TextKit's.
- [ ] `guide-dim-tabs` — cleanup: the dimming past the column guide counts a tab as one character, while the guide's line is drawn in digit widths, so on a tab-indented line the dimming starts later than the line. Count each tab to the tab stop the text system lays it out at (find first what tab stops the editor's paragraph style gives, and whether they fall on whole columns), so dimming and line agree; test tab-indented lines, a tab past the guide, and a line with no tabs unchanged.

## Milestone — Render and view

**Done when:** editing re-renders the model, errors land on their lines, and
customizer parameters have native controls, and every variant of a file
exports to its own named file in one batch. **Status:** open.

- [ ] `openscad-locate` — a Render button; the first press asks where OpenSCAD is installed (remembered across launches) or links to its download. Any version other than 2026.10.31 is refused with a message naming the required version and linking to its download. The editor stays fully usable without it.
- [ ] `confirm-app-review-openscad` — confirm with App Review (a pre-submission question, or a TestFlight build) that a Mac App Store app may run the user's separately installed OpenSCAD through its command-line tool. Guideline 2.5.2 bars executing code that changes the app's features; if the answer is no, `decide-render-engine` reopens.
- [ ] `render-pipeline` — async, cancellable renders through the chosen engine; every failure is logged and reported.
- [ ] `mesh-viewer` — import the rendered mesh and display it with drag-to-orbit and zoom buttons. Check Spru's `Mesh+RenderData.swift` first.
- [ ] `decide-repeated-warnings` — how the editor shows a warning OpenSCAD repeats each time code runs (a warning inside a 100-step loop prints 100 times): each distinct message once per line, every occurrence, or a count. The evaluator keeps every occurrence; this decides only the display.
- [ ] `error-markers` — parse OpenSCAD's error output into markers on their lines (`line-markers`).
- [ ] `customizer-controls` — native controls from `// [min:step:max]` annotations, offering only values OpenSCAD will honour. A whole drag or choice is one undo step.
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

**Done when:** an installed release build passes every check below, each one
something only an installed copy can show. **Status:** open.

- [ ] `app-shortcuts-check` — with a release build in /Applications, SCADEditor is listed in System Settings › Keyboard › Keyboard Shortcuts… › App Shortcuts; a key given there to Refactor › Inline (by its title alone) shows in the menu, works, and shows in Settings › Shortcuts on switching back; removing it restores ⌥⌘I.

## Milestone — Lessons

**Done when:** the first launch opens lessons that build a parametric storage system the reader wants to make, each lesson opens as the reader's own copy, and every cheat-sheet entry outside the exclusions is used in a lesson. It doesn't gate a release. **Status:** open.

- [ ] `teaching-presentation` — a projector-friendly theme, with a theme picker in Settings (Standard, Presentation) beside the color wells, and a large-font presentation mode for classes. Settled here, once most of the editor, the render and the native preview exist, so what a class needs to see is known.
- [ ] `decide-lesson-options` — lesson planning: which tools the lessons highlight and the task each fits, which settles the open options (what hanging hangs from, what the grid layout is, where a honeycomb of hex bins goes), and the cheat-sheet entries left out, as few as possible.
- [ ] `lesson-models` — the lessons as files, building one parametric storage system up from `cube([80, 60, 30]);`, each feature entering where the build needs it; lesson 0 is the finished model with presets. Options: shape (rectangle, rounded rectangle, hexagon, regular polygon, round); layout (flat, stacking, hanging, grid); compartments (none, even grid, uneven ratios, radial); walls (straight or tapered, sharp or rounded); lid (snug or loose lip; plain, hexagon pattern, engraved name); pull (turned, twisted, polyhedral gem, finger notch); every part laid out flat for printing, with `assert`, `echo`, modifiers and customizer sections. A folder per part (`Basics/`, then the build), each numbered from `01`; a lesson `use`s every earlier file whose modules it calls (`use` isn't transitive). Basics and the early build stay inside the native preview's subset; later options may use `hull`, `offset`, `minkowski` or `text` and say they render through OpenSCAD. Every cheat-sheet entry outside the exclusions appears in a lesson, traced in a table. Each lesson is a CC0 fixture in `Fixtures/Lessons/`, checked against `Golden/` with no messages. The lesson list is approved before the files are written.
- [ ] `lessons-document` — `Lessons.md`: a section per lesson explaining its new idea and linking to the cheat sheet; the customizer lesson points at the app's own parameter panel.
- [ ] `spike-markdown-blocks` — confirm on a real lessons document that Foundation's full-syntax Markdown parse keeps its blocks (headings, paragraphs, code blocks, lists) as presentation intents a native view can draw; record it in `Spikes/`.
- [ ] `lessons-window` — a read-only window drawing the lessons Markdown with the block renderer `spike-markdown-blocks` confirms. Each lesson has an Open button: it asks where to put your copy, copies the lessons there and opens that lesson's copy, so every `use` resolves; the lessons shipped in the app are never written.
- [ ] `help-menu` — the lessons window opens on the first launch only (a versioned key in the app's key-value storage); Help › Open Lessons reopens it; Help › OpenSCAD Cheat Sheet opens openscad.org/cheatsheet in the browser.

## Milestone — Version 2

**Done when:** jumping to a definition and refactoring reach across files, and each exploration below is decided, and what it decides is built or recorded as not wanted. Not part of the first release. **Status:** open.

- [ ] `decide-cross-file-jump` — decide, before building the jump: whether a jump into another file opens an ordinary, editable document window (saving only when macOS allows: library folders come back through read-only bookmarks after a relaunch, so measure first whether `openDocument(at:)` on such a file opens read-only or fails at Save) or always a read-only one; whether Go Back (⌃⌘←) is one history across windows, bringing the original forward, or each window's own; and whether ⌘-click on the path in `use <…>` or `include <…>` opens that file too.
- [ ] `jump-to-definition-cross-file` — a name defined in a `use`d or `include`d file opens that file at its definition, through the folders already granted (asking for one per `library-access-prompt` if needed), resolved as scope resolution resolves it.
- [ ] `refactor-cross-file` — extend rename and shadow detection across `use` and `include`. A rename across files is one undo step in each file it changes.
- [ ] `explore-proportional-fonts` — whether the editor should offer proportional fonts: their glyphs differ in width, so the column guide and alignment, measured in digit widths, no longer line up (cues no longer change the face, so bold and italic widths no longer matter). Explore what other editors do and what a proportional font would need (the guide by a measured width); until then, the font setting offers monospaced families.
