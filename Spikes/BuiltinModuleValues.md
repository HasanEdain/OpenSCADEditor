# Spike — built-in modules' warnings about their values

`builtin-module-values`, 2026-12-10. **Question:** which warnings does
OpenSCAD 2026.10.31 give about a built-in module's argument values while it
evaluates the file (not while it builds geometry, which the editor leaves to
the render), and in what words?

## Method

Every parameter of every module in `BuiltinModuleParameters`, one call a
line, given each of 16 values by name: `undef`, `true`, `"s"`, `[]`, `[1]`,
`[1, 2]`, `[1, 2, 3]`, `[1, 2, 3, 4]`, `-1`, `0`, `2`, `0/0`, `1/0`,
`[1, "a", 3]`, `[0 : 2]`, `[[1, 2], [3, 4]]`; a module taking children got
`square(1)`. 1,313 lines, run once with `-o x.csg --enable=roof` (0.2 s),
which evaluates the tree without building geometry; 454 messages. Then about
80 lines by hand for what one parameter alone can't show: pairs of
parameters, ranges of values, and the `$` facet variables.

## Results

Wherever a message shows a value, it is written as `echo` writes it
(`nan`, `inf`, a range as `[0 : 1 : 2]`). Each comes on the call's line.

| Family | Modules | Messages |
|---|---|---|
| Vector conversion | `cube`, `square`, `translate`, `mirror`, `scale`, `rotate`, `import`'s `origin` | `Unable to convert cube(size=<v>, ...) parameter to a number or a vec3 of numbers` (`square`: `vec2`); `Unable to convert translate(<v>) parameter to a vec3 or vec2 of numbers` (`mirror` the same); `… scale(<v>) parameter to a number or a vec3 or vec2 of numbers`; `Problem converting rotate(a=<v>) parameter` or `rotate(..., v=<v>)`; `When parameter a is supplied as vector, v is ignored rotate(a=<a>, v=<v>)`; `Unable to convert import(..., origin=<v>) parameter to vec2`. |
| Points, paths and faces | `polygon`, `polyhedron` | `Unable to convert points = <v> to a vector of coordinates`; `points[i] = <v> to a vec2 of numbers` (`vec3` for `polyhedron`); `paths = <v>` and `faces = <v> to a vector of vector of point indices`; `paths[i][j] = <v> to a number`; `Point index N is out of bounds (from paths[i][j])` (or `faces`). `polyhedron` with no faces warns about `faces = undef`. |
| Radius and diameter | `circle`, `sphere`, `cylinder`, `offset` | `Ignoring radius variable "r" as diameter "d" is defined too.` (`r1`/`d1`, `r2`/`d2`); `Cylinder parameters ambiguous` (`r` or `d` beside `r1`, `r2`, `d1` or `d2`); `Ignoring "delta" argument as "r" is defined too.` |
| Typed parameters | `text` (every parameter), `sphere`'s `style`, `linear_extrude`, `rotate_extrude` | `text(..., size=<v>) Invalid type: expected number, found <type>` (`string` for the string parameters); `sphere`'s has no name: `(..., style=<v>) Invalid type: …`, and a string other than `"orig"` or `"octa"` gives `sphere(style="s") is not "orig" or "octa", using "orig"`. `linear_extrude`: `height when specified should be a number`, `v when specified should be a 3d vector`, `linear_extrude(..., scale=<v>) could not be converted`, `slices` and `segments` as `text`'s or `argument cannot be infinite or nan`, `Specified both "height" and "h"`. `rotate_extrude`: `Specified both "angle" and "a"`. |
| Colour | `color` | `Unable to parse color "<s>"` for a name or `#` code it doesn't know; `color() expects numbers between 0.0 and 1.0. Value of 2.0 is out of range`, once for each component out of range; `color() expects alpha between 0.0 and 1.0. Value of <v> is out of range`. |
| Facets | `circle`, `sphere`, `cylinder`, `rotate_extrude`, `linear_extrude` | `$fn negative - setting to 0`, `$fs too small - clamping to 0.010000`, `$fa too small - clamping to 0.010000`, from each module that reads them: `linear_extrude(…) circle(…)` warns twice. |
| No line | `import` | `Invalid dpi value giving, …` and the deprecations of `filename=` and `layername=` name no line; fixtures mark them `(no line)`, which isn't compared. |

When a call gives several, they come in the order the module reads its
parameters, not the order written (`text(1, size = "x")` warns about `size`
first). The facet warnings come before the radius ones.

Silent for every single value: `resize`, `offset`, `multmatrix`, `surface`,
`projection`, `minkowski`, `render`, `rotate_extrude`'s `angle`, `circle`'s,
`sphere`'s and `cylinder`'s sizes, and every `convexity`. Negative or zero
sizes say nothing here: what they do is the render's.

## Follow-on

Each family is its own work. The colour names are a table of their own:
OpenSCAD takes the CSS names in any case, `rebeccapurple` and `transparent`
among them, and `#` codes of 3, 4, 6 or 8 digits. The probe set above is the oracle a test
can run, as `BuiltinModuleParameterTests` runs its probes: the same lines
through OpenSCAD and the editor, compared line by line for each family as
it lands.
