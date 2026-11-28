# Spike — Find inside folds

**Question:** the find bar skips folded text. Why, and is there a public
route for it to search hidden lines, opening only the fold that holds the
match it lands on? (`spike-find-in-folds`, run 2026-11-28 on BOSL2's
`gears.scad`, every fold closed, in the editor as the app makes it.)

**Answer: our own `NSTextFinder`, with a client of our own.** The text view's
built-in finder works through a private client; ours hands the finder the
whole text and selects through the text view, so a match on a hidden line is
a selection like any other, and the editor's folding opens what holds it.

The harness is `FoldGutterSpikeTests` (`whatTheFinderSearchesWhileFolded`,
`aFinderOfOurOwnReachesFoldedText`) with `WholeTextFinderClient`; each prints
its measurements (`SPIKE …`).

## The text view's own finder

- **The text view is not the finder's client:** it doesn't conform to
  `NSTextFinderClient`; AppKit's finder uses a private object we can't read
  or change.
- **The text view's own string is whole** (731,043 characters with 3,023
  lines folded), and its visible ranges are one range of 3,163, so the
  skipping happens inside the private client, most likely by reading the
  text through the same paragraph enumeration that folding skips.

## A finder of our own

An `NSTextFinder` with the scroll view as its bar container and
`WholeTextFinderClient` as its client: `string` is the text view's whole
string, `selectedRanges` reads and sets the text view's, replacements go
through `shouldChangeText(inRanges:replacementStrings:)` and
`didChangeText()`, so they undo as the text view's own.

Searching for `positional` (76 matches, 70 on hidden lines):

| Find Next lands on | Folds it opened | On screen after |
|---|---|---|
| 1040, a shown line | 0 | yes |
| 1083, a shown line | 0 | yes |
| 1451, hidden | 1 | yes |
| 2046, hidden | 2 (nested) | yes |
| 2759, hidden, in a fold the last step opened | 0 | yes |

- **Find Next and Previous reach hidden lines,** and the editor's own
  `FoldState.reveal` opens only the folds holding the match.
- **Select All selected all 76 and opened none:** the editor reveals only
  for the selection's first range, which here was on a shown line. That
  is the behaviour asked for (Find All doesn't open folds), but by accident;
  `find-in-folds` should make it deliberate.
- **The finder and its client must outlive any pending find indicator:**
  `NSTextFinder` holds its client `unowned(unsafe)`, and the delayed
  indicator update crashed the test host once the client was freed
  (`KeptAlive` keeps them in tests; the editor owns them for the window's life).

## Searching as you type (measured 2026-11-28, after `find-in-folds`)

In the app the finder searches as you type, and there Find Next **doesn't
select**: it only scrolls the client to the match (`scrollRangeToVisible`)
and draws the indicator over its rectangles. Opening folds on the selection
alone left a match on a hidden line shown on nothing, so Find Next seemed
stuck. Folds now open when the finder scrolls to a match; Find All still
only selects, so it still opens none.

- **Tests of it must yield, not spin:** the background search reports on
  the main queue, which a nested run loop inside a main-actor test never
  drains; a `Task.sleep` does. A key window isn't needed. The earlier
  probes searched on demand for this reason, and missed the difference.

## What follows

`find-in-folds` replaces the text view's find bar with this finder: the text
view stops using its own (`usesFindBar = false`) and passes the find actions
it receives (`performTextFinderAction:`) to ours, which the coordinator owns;
the finder is told before the text changes (`noteClientStringWillChange()`),
as incremental search requires; Select All reveals nothing.
