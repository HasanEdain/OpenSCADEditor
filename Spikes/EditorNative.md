# Spike — a native TextKit 2 editor driven by the parser

**Question:** can a TextKit 2 `NSTextView` color OpenSCAD, highlight bracket
pairs and fold regions, all driven by our parser, and how fast is it?
(`spike-editor-native`, run 2026-11-26 on `Engine/Benchmark/BenchmarkComplex.scad`.)

**Answer: yes, but rendering attributes don't redraw by themselves.** Coloring,
pairing and folding all worked once the text was redrawn after each change, and
nothing public redraws it. How the editor shows colors is therefore a decision
(`decide-coloring-mechanism`). Reanalysing a large file on every keystroke is
too slow on the main thread.

The harness is the **Editor spike** tab (`SCADEditor/Spike/`). It analyses the
document with `DocumentAnalysis` (`SCADEditor/Editor/`): one parse gives the
tree, scope resolution, coloring spans, bracket pairs and fold regions, all
tested in `EditorAnalysisTests`. It logs to subsystem
`com.npcdevelopment.scadeditor`, category `spike`.

## What worked

- **Coloring from the tree:** every span came from tokens plus scope
  resolution: keywords, numbers, strings, comments, `$` variables, modules and
  functions the file defines, and built-ins. Nothing used a pattern of its own.
- **Folding** by returning `false` from
  `NSTextContentManagerDelegate.textContentManager(_:shouldEnumerate:options:)`
  for each hidden line's paragraph, then `invalidateLayout(for:)` and
  `textViewportLayoutController.layoutViewport()`. Lines hid and came back.
- **Bracket pairs** from the tree, so a bracket in a string or comment pairs
  with nothing; the pair at the caret was highlighted, once it was redrawn.

## TextKit 2 rendering attributes, as measured

Measured offscreen with a TextKit 2 `NSTextView`, then confirmed in the window:

| Action | Validator called? | Attributes afterwards |
|---|---|---|
| First layout | yes, once per fragment | set |
| `invalidateRenderingAttributes(for:)` | never again, even after layout is redone | cleared |
| `invalidateLayout(for:)` and layout again | no | kept |
| `setRenderingAttributes(_:for:)` directly | n/a | set |
| An edit through the text view | for the edited paragraphs only | others kept, shifted |
| A new paragraph | for it | set |

- **`renderingAttributesValidator` runs once per fragment**, when it is first
  laid out. Invalidating rendering attributes only clears them; the first run
  turned text white this way (white being dark mode's text color).
- **Setting rendering attributes doesn't redraw the text.** The window showed a
  new caret pair only where a selection had just been drawn, and left an old
  pair highlighted after it was gone. Nothing public made the fragment redraw:
  `needsDisplay` on the text view, `setNeedsDisplay(_:)` on the fragment's
  frame, `invalidateLayout(for:)` with `layoutViewport()`, and
  `invalidateRenderingAttributes(for:)` all left it as drawn.
- Each fragment draws in its own private `_NSTextViewportElementView`. Marking
  every view under the text view `needsDisplay`, those included, made coloring
  and pairing correct after every edit and caret move. It depends on private
  view structure, so it is evidence, not a mechanism to ship.
- The spike's pair background, `NSColor.findHighlightColor`, has too little
  contrast with dark mode's white text; the theme must pick a pair color for
  contrast with the text over it (`syntax-coloring`).

## Timings

Debug build. Analysis is the whole `DocumentAnalysis`: parse, resolve, spans,
pairs, folds.

| Document | Lines | Analysis | Parse | Resolve |
|---|---|---|---|---|
| `BenchmarkComplex.scad` | 67 | 3.5 ms | 2.5 ms | 0.3 ms |
| the same ×100 | 6,700 | 340 ms | 237 ms | 29 ms |
| ×100, typing in the window | 6,800 | 311 ms mean over 9 edits, longest 326 ms | | |

At 6,800 lines typing lagged noticeably ("a little laggy, but not horrible").
The analysis runs on the main thread after each keystroke and parsing is most
of it.
