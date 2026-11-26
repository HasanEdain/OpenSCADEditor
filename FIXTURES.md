# Fixtures to write

The `.scad` test fixtures for the parser, scope resolution, refactorings,
errors, and native preview. The author writes each one by hand, so the author
owns its copyright and it ships under the project's licence. They go in
`Fixtures/` at the repo root. Check each off as it lands; when all are done,
this list folds into `author-fixtures` in `PLAN.md`.

Each entry says what the file must contain. Keep each file small, about the
size of a classroom example.

## Your examples

- [ ] `examples` — copy the eight files from `SCAD_Examples` (including the corrected `SimpleUnion` and the new `SimpleIntersection`) into `Fixtures/`.

## Language

- [ ] `Transforms.scad` — `translate`, `rotate`, `scale`, `mirror`, and `multmatrix` on primitives, including transforms nested inside transforms.
- [ ] `NamedArguments.scad` — the same primitives with named arguments (`cube(size=…, center=true)`, `cylinder(h=…, r=…)`, `d=`, `r1=`/`r2=`), and one call mixing positional and named.
- [ ] `Expressions.scad` — arithmetic and its precedence, unary minus, comparisons, `&&`/`||`/`!`, the `? :` conditional, vectors, indexing, and ranges `[a:b]` and `[a:step:b]`.
- [ ] `CommentsAndStrings.scad` — line and block comments, a comment containing braces and quotes, strings with escapes, and a string with non-ASCII text (an accented letter and an emoji).
- [ ] `Modules.scad` — modules with parameters and default values, `children()`, and a module that calls another.
- [ ] `Functions.scad` — functions, a recursive function, `let()`, and a list comprehension.
- [ ] `Control.scad` — `for` over a range and over a list, nested `for`, `intersection_for`, and `if`/`else`.
- [ ] `Extrusions.scad` — `square`, `circle`, and `polygon`, then `linear_extrude` (with `twist` and `scale`) and `rotate_extrude`.
- [ ] `Polyhedron.scad` — one `polyhedron` with explicit points and faces.
- [ ] `UseInclude/` — a main file plus a library, with one `use <…>` and one `include <…>`, written so the difference shows (`use` skips the library's top-level code).
- [ ] `Customizer.scad` — parameters with `// [min:max:step]`, a dropdown `// [a, b, c]`, and `/* [Section] */` groups.
- [ ] `Facets.scad` — `$fn`, `$fa`, and `$fs` varied on small and large circles and spheres, including `$fn=3` and `$fn=5`.

## Scope

- [ ] `ShadowParameter.scad` — a top-level variable and a module parameter with the same name, each used.
- [ ] `LastAssignmentWins.scad` — `x = 1; echo(x); x = 2;` at top level, and the same pattern inside a module.
- [ ] `DollarVariables.scad` — `$fn` set at top level, overridden in a call (`part($fn=8)`), and read inside a module that doesn't take it as a parameter; plus one custom `$` variable.
- [ ] `BlockScope.scad` — variables assigned inside `if`, `for`, and a module body, and a `let`, with a same-named variable outside each.

## Refactoring

- [ ] `RefactorTargets.scad` — an expression repeated enough to extract into a module; a variable used once, to inline; and a variable whose inlining would change meaning because its expression uses a name shadowed where it's used.

## Errors

- [ ] `SyntaxError.scad` — one missing semicolon.
- [ ] `UndefinedNames.scad` — a call to a module that doesn't exist, and a use of an undefined variable.

## Native preview boundary

- [ ] `Unsupported.scad` — supported shapes beside `minkowski`, `hull`, `offset`, `text`, and `import`, with one unsupported operation nested inside a transform that holds supported children.

## Edge cases

- [ ] `Empty.scad` — an empty file.
- [ ] `OnlyComments.scad` — comments and nothing else.
