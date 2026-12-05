# Facet settings against render time (`spike-fn-speed`)

**Question:** what `$fn`, or `$fa`/`$fs` pair, should the owner write at the
top of a model so working renders don't keep them waiting?

**Method:** `Tools/fn-spike.sh` renders each model once per setting as
SCADEditor does (OpenSCAD 2026.10.31, Manifold, binary STL), overriding the
file's own `$fn`, `$fa` and `$fs` with `-D`, and records OpenSCAD's time and
the triangle count, with a picture of each for judging the curves. Getting a
model on screen after OpenSCAD costs 1–2 ms per thousand triangles
(`render-timing`), so OpenSCAD's time is the wait. Run 2026-12-04 on an M-series
MacBook Pro; the pictures stayed in `/tmp/fn-spike`, outside the repo.

## Results

**testGeometry** (a test file: a difference of a cube and a sphere, a cone):

| Setting | Seconds | Triangles |
|---|---|---|
| `$fn=12` | 0.15 (OpenSCAD's start-up included) | 456 |
| `$fn=24` | 0.07 | 1,048 |
| `$fn=48` | 0.08 | 3,064 |
| `$fn=100` | 0.11 | 11,576 |
| `$fn=150` | 0.15 | 24,724 |
| `$fa=12; $fs=2` (OpenSCAD's default) | 0.10 | 1,428 |
| `$fa=6; $fs=0.5` | 0.09 | 4,568 |
| `$fa=2; $fs=0.2` | 0.19 | 35,064 |
| `$fa=1; $fs=0.1` | 0.50 | 134,936 |

**ShapeSorter** (the owner's; its pegs set `$fn` 3–8 in their calls, as
shapes): 0.07–0.08 s at every setting, 854–5,514 triangles.

**Kitchen** (the owner's coupon): 0.24–0.36 s and 17,556 triangles at every
setting; its curves take their facets inside its libraries, out of reach of
a top-level setting. It needs OpenSCAD's experimental `import-function` and
`object-function`: stock OpenSCAD, as SCADEditor runs it, renders it empty.

**PotbelliedStove** (the owner's, "really slow"), from its own
`$fa=6; $fs=0.1`:

| Setting | Seconds | Triangles |
|---|---|---|
| `$fa=12; $fs=2` | 44.9 | 130,196 |
| `$fa=6; $fs=0.5` | 46.3 | 132,788 |
| `$fa=6; $fs=0.3` | 45.4 | 134,948 |
| `$fa=6; $fs=0.1` (its own) | 44.5 | 137,972 |
| `$fn=24` | 46.0 | 132,788 |
| `$fn=48` | 44.5 | 136,244 |

## What it shows

- **Facets are not what makes a model slow.** Across the owner's models, no
  setting short of `$fa=1; $fs=0.1` cost a tenth of a second, and the slow
  model took 45 s at OpenSCAD's coarsest default as at its own setting.
- **The stove's time is `legSweptBack()`:** each band along the leg
  intersects the whole leg mesh with a slab twice (for its `hull()` and its
  `projection()`), so the time grows with the number of bands
  (`sweepBandMM`), whatever the facets.
- **Very fine settings do cost:** `$fa=1; $fs=0.1` made 4–5× the time and
  ~100× the triangles of `$fa=6; $fs=0.5` on the test file.
- **A top-level setting reaches only top-level curves:** a `$fn` in a call,
  or one set inside a library, is untouched by it.

What to recommend is `decide-fn-practice`.
