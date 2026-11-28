# Spike — hiding fold lines and a gutter, on gears.scad

**Question:** before folding is built, can TextKit 2 hide a fold's lines
cheaply on a real file, what do the caret, find and scrolling do around
hidden lines, and does a gutter work beside a TextKit 2 text view?
(`spike-fold-gutter`, run 2026-11-28 on BOSL2's `gears.scad`, 11,244 lines,
in the editor as the app makes it, Debug.)

**Answer: yes to both.** Skipping paragraphs hides lines in milliseconds,
and an `NSRulerView` draws beside the text without dropping TextKit 2. Two
things the folding leaf must handle: a caret or find match can land on a
hidden line, and the text view's height is a poor estimate while folded.

The harness is `FoldGutterSpikeTests` (`SCADEditorTests`), with
`HiddenLines`, a content manager delegate that skips the paragraphs of
hidden lines, and `CountingRuler`. Each test prints its measurements
(`SPIKE …` in the test log); run it again to remeasure.

## Hiding lines

Returning `false` from
`NSTextContentManagerDelegate.textContentManager(_:shouldEnumerate:options:)`
for a hidden line's paragraph, then `invalidateLayout(for:)` on the document
and `layoutViewport()`:

| Measure | Result |
|---|---|
| Folding all 687 regions (3,023 of 11,244 lines hidden) | 2.4–3.5 ms |
| Unfolding them all | 1.4 ms; 33 ms once the whole document had been laid out |
| Delegate calls while folded | 478, only for what was laid out |
| Scrolling while folded, 20 steps | 1.1 ms mean, 4.4 ms longest |

- **The height is an estimate, and folding makes it worse.** TextKit 2 lays
  out only what is in view and estimates the rest. Unfolded, the estimate
  was 245,703 pt against a real 199,952 (+23%). Folded, it rose to
  366,117 pt while the real height fell to 149,072 (−25%). The scroller is
  off until the text below is laid out. Laying out the whole document gives
  the real height but costs 237 ms, too long to do on every fold.

## The caret and find around hidden lines

- **Arrow keys skip hidden lines.** With a fold on line 31 hiding 32–36,
  ↓ from the end of line 31 lands on line 37, and ↑ goes back to 31.
- **A caret set on a hidden line has no place on screen**
  (`firstRect(forCharacterRange:)` is zero). A click can't put it there,
  but a find, a jump or undo can: the fold must open (`folding`).
- **Find reaches hidden lines.** With every fold closed, Select All of
  `module` selected 259 matches, 13 of them on hidden lines. These too must
  open their folds.

## A gutter

An `NSRulerView` as the scroll view's vertical ruler, with the text view as
its client:

- **The text view stays TextKit 2** (`textLayoutManager` is still set after
  the ruler is attached and drawn).
- **It sits beside the text, not over it.** The 40 pt ruler is placed at the
  scroll view's left edge, and the clip view is inset to match: the text
  view's visible rect starts at x = −40.
- **It draws when asked, and again after a scroll:**
  `drawHashMarksAndLabels(in:)` ran for the ruler's whole band. In this
  offscreen test it had to be drawn into a bitmap; a window draws it.
- **Finding the rows in view is cheap:** enumerating the 44 layout fragments
  in the viewport took 0.09 ms, so the gutter can draw per-line controls on
  each scroll.

## What follows

- `editor-gutter` builds the gutter as an `NSRulerView` subclass, drawing
  only the rows in view, from the viewport's layout fragments.
- `folding` hides lines this way, opens a fold when the selection lands in
  it (caret, find, jump, undo), and accepts the estimated height; making the
  scroller exact while folded would need a full layout (237 ms here), which
  is left out unless it proves to matter.
