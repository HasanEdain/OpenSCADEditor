# Spike — which experimental features change what the editor shows

`features-survey`, 2026-12-10. **Question:** of OpenSCAD 2026.10.31's
experimental features the editor doesn't yet follow, which change what the
editor evaluates or reports (values, echoes, warnings, and the refactorings'
judgement of what keeps the model), so each needs a `feature-<name>` leaf?

`import-function` and `object-function` are already followed
(`feature-import-function`, `feature-object-function`). OpenSCAD's own renders
already enable every feature its preferences turn on (`features-render`), so
what a feature does to geometry alone reaches the model view without the
editor doing anything.

## Method

For each feature, a probe file run through the pinned OpenSCAD with
`-o x.csg`, once without the feature and once with `--enable=<name>`,
comparing the `ECHO:` and `WARNING:` lines and the exported `.csg`. Then the
same probes through the editor's `Evaluation` and `ScopeResolution`, with and
without the feature in `features`. The three features that sound like they
only affect the GUI were also run over one file that uses everything here
(swizzles, a `for`, `roof`, `object()`, `import()`).

## Results

| Feature | What it changes in OpenSCAD | Effect on the editor | Leaf |
|---|---|---|---|
| `roof` | Adds the module `roof(method, convexity)`. Off, each call warns `Experimental builtin module 'roof' is not enabled`, then `Ignoring unknown module 'roof'`. On, it is known; an unknown `method` (a string or anything else) warns `Unknown roof method '<value>'. Using 'voronoi'.` | Off, the editor gives only the second warning; on, it still warns `roof` is unknown. Wrong both ways. | `feature-roof` |
| `vector-swizzle` | `.x`, `.y`, `.z` gain `.w` and the colour names `r g b a`, and two to four letters make a vector: `v.xy` is `[1, 2]`, `v.zyx` `[3, 2, 1]`, `v.xxxx` `[1, 1, 1, 1]`, `v.rgba` all four. Five letters, or `x` mixed with `r`, is `undef`. A letter past the end is `undef` alone but an `undef` element in a vector (`[1].y` is `undef`, `[1].yx` is `[undef, 1]`). Strings and `undef` give `undef`. No warnings either way. | The editor reads only `.x .y .z`, so its values differ when on. Off it matches (`.w` is silently `undef`). | `feature-vector-swizzle` |
| `lazy-union` | `for`, `if`, `let` and a module's `children()` stop wrapping their children in a `group()`: each becomes a child of the enclosing operation. `difference() { for (…) a; c; }` then subtracts from the loop's first element only. No message changes. | Values and messages are the same. But the refactorings' grouping rule (Extract, Surround With, which refuse any grouping that changes the model) is stock OpenSCAD's, so with `lazy-union` on, a refactoring it allows can change the model. | `feature-lazy-union` |
| `discretization-by-error` | Adds `$fe` to each curved primitive's `.csg` arguments, which changes the facet count in a render. `$fe` has no default: read before it is set, it warns `Ignoring unknown variable "$fe"` with the feature on or off. | None: the editor's values and messages are the same, and the geometry comes from OpenSCAD's render, which enables it. | none |
| `predictible-output` | Nothing in the probes' echoes, messages or `.csg`; it orders geometry output. | None. | none |
| `vertex-object-renderers-indexing` | Nothing in echoes, messages or `.csg` (GUI renderer). | None. | none |
| `input-driver-dbus` | Nothing in echoes, messages or `.csg` (GUI input device). | None. | none |
| `ai-features` | Nothing in echoes, messages or `.csg`; no gated built-in names found. | None. | none |

The `.csg` comparisons for `lazy-union` and `discretization-by-error` were
read by hand; the other five exported byte-identical `.csg` files.

## Follow-on

Settings marks any enabled feature the editor doesn't follow. The five with
no effect on the editor are therefore marked though there is nothing to
follow; whether to stop marking them is a decision for the plan, not this
spike.
