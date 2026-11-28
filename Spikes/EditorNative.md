# Spike — a native TextKit 2 editor driven by the parser

**Question:** can a TextKit 2 `NSTextView` color OpenSCAD, highlight bracket
pairs and fold regions, all driven by our parser, and how fast is it?
(`spike-editor-native`, run 2026-11-26 on `Engine/Benchmark/BenchmarkComplex.scad`.)

**Answer: yes, but rendering attributes don't redraw by themselves.** Coloring,
pairing and folding all worked once the text was redrawn after each change, and
nothing public redraws it. So the editor shows colors as display attributes in
the text storage, on the lines in view (`ENGINEERING_LOCAL.md`). Reanalysing a
large file on every keystroke is too slow on the main thread.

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

## Real libraries, in a Release build

The same analysis code, built into a command-line tool with `-O` and run on
the largest files of four popular libraries (2026-11-26, best of 5):

| File | Lines | Size | Debug | Release | Release parse |
|---|---|---|---|---|---|
| BOSL2 `gears.scad` (BOSL2's longest) | 11,245 | 713 KB | 846 ms | 116 ms | 83 ms |
| BOSL2 `shapes3d.scad` | 5,916 | 315 KB | 318 ms | 43 ms | 31 ms |
| BOSL `transforms.scad` (BOSL's longest) | 2,373 | 74 KB | 60 ms | 8.3 ms | 5.9 ms |
| NopSCADlib `vitamins/pcb.scad` (its longest) | 1,476 | 52 KB | 99 ms | 13.7 ms | 9.6 ms |
| MCAD `involute_gears.scad` | 848 | 28 KB | 35 ms | 5.0 ms | 3.6 ms |

- Release is about 7 times faster than Debug. Files up to about 2,500 lines
  reanalyse within a frame (16 ms); BOSL2's largest don't. Timed by stage
  later (2026-11-27), lexing was 63 ms of `gears.scad`'s 85 ms parse, a
  constant cost of its own (`analysis-speed`); what must follow each
  keystroke needs only the tokens, lexed again from the edited line off the
  main thread (`live-tokens`), so no incremental tree is needed.
- About half of `gears.scad`'s lines are comments (BOSL2's documentation).
- **Parsing every file of the four libraries (527) found 23 false syntax errors**,
  21 in BOSL2 and 2 in BOSL's `compat.scad`, all one pattern: a bodiless `echo(…)` or `assert(…)` before
  a conditional's `:` (`dummy = v ? echo("…") : 0`). Fixed; the libraries now
  parse with none (`library-parse-check` keeps it so).
- The owner's own 466 `.scad` files parse with two errors, both genuine
  (OpenSCAD rejects the same lines): a zero-width space inside a name, and a
  doubled comma in a vector. The first showed OpenSCAD's wording `Identifier
  cannot contain U+200B` for a character straight after a name, now matched.
