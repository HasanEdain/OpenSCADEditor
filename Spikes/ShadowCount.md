# Spike — how often variables shadow in real code

`spike-shadow-count`, 2026-11-28. **Question:** which variable shadows should
`scope-shadow-detect` mark, so the note points at real confusion rather than
burying the file in deliberate idioms?

## Method

`ScopeResolution.shadows()` finds every variable defined in an inner scope
with the name of one visible just outside it, which it hides there. It
reports the inner binding's kind and whether its own value reads the name it
hides (`readsOuter`: `let(x = x + 1)`, `spin = default(spin, 0)` in a body, or a
default `module m(r = r)`, which OpenSCAD 2026.10.31 evaluates outside: it
echoes the outer value). `$` variables are left out: they are scoped by call.
`ShadowTests` covers each kind.

`Tools/shadow-count.sh <folder>…` compiles `Tools/ShadowCount` from the app's
own sources and counts every `.scad` under the folders, each file resolved
alone (no `use` or `include` followed, so a shadow of a library's variable
isn't seen). Release build.

Inputs: the owner's models (`~/Documents/HasanCreates/3DFDM`, 482 files today),
and the pinned libraries (`Tools/libraries.txt`: BOSL2 `1351a9f7`, BOSL
`4ce427a8`, MCAD `bd0a7ba3`, NopSCADlib `00ec2898`); BOSL2's `gears.scad` alone too.

## Results

| Source | Files (with shadows) | Shadows | Read the outer name | Don't |
|---|---|---|---|---|
| Owner's models | 482 (60) | 216 | 0 | 216: 207 parameters, 7 assignments, 2 `let` |
| BOSL2 | 67 (47) | 1800 | 1544: 1051 `let`, 489 assignments, 4 loop | 256: 123 parameters, 102 `let`, 19 loop, 12 assignments |
| `gears.scad` | 1 | 366 | 313: 283 `let`, 30 assignments | 53: 48 `let`, 2 loop, 2 assignments, 1 parameter |
| BOSL | 27 (10) | 92 | 74: 62 assignments, 12 `let` | 18: 7 parameters, 6 `let`, 5 loop |
| MCAD | 42 (7) | 67 | 16 assignments | 51 parameters |
| NopSCADlib | 391 (62) | 155 | 82: 46 assignments, 25 `let`, 11 parameters | 73: 34 parameters, 26 assignments, 10 loop, 3 `let` |

## Findings

- **Reading the outer name is the library idiom, and not only in `let`.**
  Most library shadows read what they hide: BOSL2 normalises a parameter
  with `let(x = f(x))` (1051) and just as often with an assignment in a
  module's body, `spin = default(spin, 0)` (489). Both are deliberate: the new
  value is made from the old. Excepting only `let` and loop variables, as the
  leaf first said, would still mark 489 of BOSL2's assignments and 62 of BOSL's.
- **The owner's shadows are almost all parameters** (207 of 216, in 55 of 482
  files), and none read the outer name. The common shape: a top-level
  customizer value (`width`, `height`) and a helper module whose parameter of
  the same name is passed something else. Harmless where it is a generic
  helper, and the confusion the note is for where the module meant the
  top-level value.
- **A `let` that rebinds without reading is still often deliberate:**
  `gears.scad`'s 48 are mostly `let(circ_pitch=_gear_args[0], …)`, replacing
  parameters with values the `let` before it worked out from them.
- **Loop variables rarely shadow** (none in the owner's models, 19 in BOSL2).

## Decision

Mark every shadow except one whose own value reads the name it hides, of
any kind: an assignment `spin = default(spin, 0)` and a default `r = r` are
excused as `let(x = x + 1)` is. Parameters are marked (the owner's 207), and
so is a `let` that rebinds without reading (`gears.scad`'s 48). Built by
`scope-shadow-detect` (decided 2026-11-28).
