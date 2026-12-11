# Fixtures — what each one covers

The `.scad` test fixtures for the parser, scope resolution, refactorings,
errors, and native preview. They are internal correctness checks, not
examples for users (those are the lessons in `Fixtures/Lessons/`, from
`lesson-models` in `PLAN.md`, which are checked as fixtures too): each is a
minimal input with one clear correct answer. They live in `Fixtures/` at the
repo root and are dedicated to the public domain under CC0
(`Fixtures/LICENSE`), unlike the code, which is MIT. How each kind records its
answer is in `ENGINEERING_LOCAL.md`.

This is the live index: a new fixture gets an entry here, under its folder's
heading, in the change that adds it.

Claude drafts each fixture from the OpenSCAD manual, written fresh: nothing is
copied from the manual's examples (CC BY-SA) or OpenSCAD's own tests (GPL).
Where the manual is unclear, Claude asks, and settles the answer by rendering
on 2026.10.31. The author reviews and approves each batch before it is
committed. The first fixtures, up to `CylinderDiameter.scad`, the author wrote
by hand.

Each entry says what the file contains. Each file exercises one thing; a
simple second use is fine. Each heading names its folder in `Fixtures/`.
A library (a file that draws nothing at its top level) sits in a `Library/`
folder beside the fixtures that use it.

## Your examples (`Examples/`)

- The eight files from `SCAD_Examples`, the author's own classroom examples.

## Language

### Primitives (`Language/Primitives/`)

- `Pyramid.scad` — a `cylinder` with `$fn=3` and a top radius of 0; also the mixed-argument fixture: named arguments followed by a positional `true`. In 2026.10.31 the `true` binds to `center` (the pyramid renders centred, 4 facets, no warnings).
- `Cone.scad` — a `cylinder` with `r1=` and `r2=`; also the geometry engine's cone-to-a-point case (`r2=0`).
- `Color.scad` — every argument form of `color()`: name, name with alpha, vector, vector with alpha, and hex (long and short, each with and without alpha).

### Transforms (`Language/Transforms/`)

- `Translate.scad` — `translate` on a primitive.
- `Rotate.scad` — `rotate` by a vector of angles on a primitive.
- `Scale.scad` — `scale` by a vector on a primitive.
- `Mirror.scad` — `mirror` on a primitive whose mirrored shape differs from the original (the pyramid, flipped apex-down).
- `Multmatrix.scad` — `multmatrix` with an explicit 3×4 matrix on a primitive; also the geometry engine's shear case.
- `NestedTransforms.scad` — one transform nested inside another, around a single primitive (e.g. `rotate` around a non-uniform `scale` around a cube); no modules or `color`.
- `TransformOrder.scad` — the same two transforms nested in both orders, side by side, inline, separated by a `translate`, showing that order changes the result.

### Named arguments (`Language/NamedArguments/`)

- `NamedCube.scad` — `cube(size=…, center=true)`, with a vector size.
- `NamedCylinder.scad` — `cylinder(h=…, r=…)`.
- `CylinderDiameter.scad` — `cylinder` with `d=`.

### Arguments (`Language/Arguments/`)

- `PositionalAfterNamed.scad` — asserts that an unnamed argument takes the next parameter not already named, in a function and a module.
- `ArgumentWarnings.scad` — each of OpenSCAD's argument warnings on its line, for user modules and the built-ins `cube`, `hull`, `children` and `assert`; a `$` name says nothing.

### Expressions (`Language/Expressions/`)

- `Arithmetic.scad` — `+`, `-`, `*`, `/`, `%`, `^`, with expressions whose result depends on precedence and grouping.
- `UnaryMinus.scad` — unary minus on a number, a variable, and a parenthesized expression.
- `Comparisons.scad` — `<`, `<=`, `>`, `>=`, `==`, `!=`.
- `Logic.scad` — `&&`, `||`, and `!`.
- `Conditional.scad` — the `? :` conditional, including one nested inside another.
- `Vectors.scad` — vector literals, including a nested vector.
- `Indexing.scad` — indexing a vector, including a nested index (`v[1][0]`).
- `Ranges.scad` — ranges `[a:b]` and `[a:step:b]`.
- `VectorSwizzle.scad` — under `vector-swizzle`, `.w`, the colour letters and letter runs (`v.yx`, `c.rgb`) picking elements.
- `VectorSwizzleOff.scad` — without the feature, only `.x`, `.y` and `.z` name elements; `.w` and runs are `undef`.

### Comments and strings (`Language/CommentsAndStrings/`)

- `LineComments.scad` — `//` comments on their own lines and after code.
- `BlockComments.scad` — `/* */` comments, one spanning several lines and one inside a line of code.
- `CommentPunctuation.scad` — comments containing braces and quotes.
- `StringEscapes.scad` — strings with escapes (`\"`, `\\`, `\n`, `\t`, `\r`, and `\x`, `\u`, `\U` with hex digits).
- `NonASCIIStrings.scad` — a string with an accented letter and one with an emoji.

### Modules (`Language/Modules/`)

- `Module.scad` — a module with parameters, called.
- `ModuleBeforeDefinition.scad` — a module called above the line that defines it.
- `ModuleDefaults.scad` — a module with default parameter values, called with and without them.
- `Children.scad` — a module that uses `children()`.
- `ModuleCallsModule.scad` — a module that calls another.

### Functions (`Language/Functions/`)

- `Function.scad` — a function, used in a shape's arguments.
- `RecursiveFunction.scad` — a recursive function.
- `Let.scad` — `let()` in a function and in an expression; also the `let` scope case: a `let` binding shadowing a same-named outer variable only inside the `let`.
- `ListComprehension.scad` — a list comprehension.

### Control (`Language/Control/`)

- `ForRange.scad` — `for` over a range.
- `ForList.scad` — `for` over a list.
- `NestedFor.scad` — a `for` inside a `for`.
- `IntersectionFor.scad` — `intersection_for`.
- `IfElse.scad` — `if`/`else`.

### Extrusions (`Language/Extrusions/`)

- `Square.scad` — `square`.
- `Circle.scad` — `circle`.
- `Polygon.scad` — `polygon` with explicit points.
- `LinearExtrudeTwist.scad` — `linear_extrude` with `twist`.
- `LinearExtrudeScale.scad` — `linear_extrude` with `scale`.
- `RotateExtrude.scad` — `rotate_extrude`.

### Polyhedron (`Language/Polyhedron/`)

- `Polyhedron.scad` — one `polyhedron` with explicit points and faces.

### Use and include (`Language/UseInclude/`)

- `Library/Library.scad` — a library in its own folder: a module, a function, a variable, and an `echo`, and nothing that draws.
- `Use.scad` — `use <Library/Library.scad>`, calling the module; the library's variable and `echo` are not brought in.
- `Include.scad` — `include <Library/Library.scad>`, calling the module; the library's variable and `echo` are brought in.

### Echo (`Language/Echo/`)

Their answer is OpenSCAD's `ECHO:` lines in their `.log`, in order.

- `EchoValues.scad` — how each kind of value prints: numbers (an exponent, `-0`, the infinities), strings with a quote, a tab and non-ASCII text, nested and empty vectors, `undef`, booleans, ranges, and a function literal.
- `EchoArguments.scad` — an empty `echo()`, several arguments, named arguments, and named and positional ones mixed.
- `EchoOrder.scad` — when echoes print: an `echo` in an assignment's value before any statement, then statements in order, a `for` once per pass, a module each time it is called, and an `echo` with a child.

### Customizer (`Language/Customizer/`)

- `CustomizerRange.scad` — sliders: `// [max]`, `// [min:max]` and `// [min:step:max]`, with a negative minimum and a fractional step.
- `CustomizerDropdown.scad` — dropdowns of plain numbers, plain strings, and labelled values (`// [1:Small, 2:Medium]`).
- `CustomizerSections.scad` — parameters in `/* [Section] */` groups, a caption, a `[Hidden]` section, and a variable after the first module, which isn't a parameter.

### Facets (`Language/Facets/`)

- `FacetCount.scad` — `$fn` varied on small and large cylinders and spheres.
- `FacetCountLow.scad` — `$fn=3` and `$fn=5` on a cylinder and a sphere, and `$fn=2`, below the minimum, on a cylinder.
- `FacetAngle.scad` — `$fa` varied on small and large cylinders and spheres, with `$fs` tiny so `$fa` decides.
- `FacetSize.scad` — `$fs` varied on small and large cylinders and spheres, with `$fa` tiny so `$fs` decides.

### Import (`Language/Import/`)

Each names `// features: import-function`; stock OpenSCAD gives `import()` no value.

- `ImportJSON.scad` — `import()` of `ImportJSON.json` beside it: a string, a number, a list, `true`, `null` as `undef` and a nested object, each checked with `assert`.
- `ImportMissing.scad` — `import()` of a file that isn't there: OpenSCAD's warning on its line, and `undef`.

### Objects (`Language/Objects/`)

Each names `// features: object-function`; stock OpenSCAD gives `object()` and `has_key()` no value.

- `ObjectFunction.scad` — `object()` from named arguments, `[key, value]` lists and other objects, applied in order: a later value keeps its place, a `[key]` entry removes a member, which set again comes last.
- `HasKey.scad` — `has_key()` for a member, one whose value is `undef`, a missing one, and an empty object.
- `ObjectWarnings.scad` — `object()` and `has_key()` given what they can't take: each warning on its line, and `undef`.

### Roof (`Language/Roof/`)

- `Roof.scad` — names `// features: roof`: `roof()` over a square with each way of giving its method, and two unknown methods, each warning on its line.
- `RoofNotEnabled.scad` — `roof()` without the feature: OpenSCAD's two warnings on its line.

## Scope (`Scope/`)

- `ShadowParameter.scad` — a top-level variable and a module parameter with the same name, each used.
- `LastAssignmentWins.scad` — `x = 1; assert(x == 2); x = 2;` at top level, with OpenSCAD's overwrite warning marked `// expect:`.
- `LastAssignmentWinsModule.scad` — the same pattern inside a module, with its warning marked.
- `DollarOverride.scad` — `$fn` set at top level, overridden in a call (`part($fn=8)`), and read inside a module that doesn't take it as a parameter.
- `CustomDollar.scad` — a custom `$` variable, set in a call and read inside the module.
- `IfScope.scad` — a variable assigned inside `if`, with a same-named variable outside.
- `ForScope.scad` — a variable assigned inside `for`, with a same-named variable outside.
- `ModuleScope.scad` — a variable assigned inside a module body, with a same-named variable outside.
- `ShadowFromOuter.scad` — a name hiding another, its own value made from the one it hides: a `let`'s argument, a parameter's default, and an assignment in a body reading the parameter it hides. The editor gives none of them a shadow note.

## Refactoring (`Refactoring/`)

- `ExtractTarget.scad` — an expression repeated enough to extract into a module.
- `InlineTarget.scad` — a variable used once, to inline.
- `InlineShadowed.scad` — a variable whose inlining would change meaning, because its expression uses a name shadowed where it's used.
- `RenameCase.scad` — a knob, the refactorings' before-and-after case: a cylinder with grips cut round its edge, a hexagonal hole through it with a hexagonal inset, and a domed top. Top-level parameters used throughout, two modules with parameters (one taking children), a loop variable and a local. Every rename in it leaves OpenSCAD's `.csg` unchanged.

## Errors (`Errors/`)

- `SyntaxError.scad` — one missing semicolon.
- `UndefinedModule.scad` — a call to a module that doesn't exist.
- `UndefinedVariable.scad` — a use of an undefined variable.

## Native preview boundary (`NativePreview/`)

- `UnsupportedMinkowski.scad` — a supported shape beside a `minkowski`.
- `UnsupportedHull.scad` — a supported shape beside a `hull`.
- `UnsupportedOffset.scad` — a supported shape beside an extruded `offset`.
- `UnsupportedText.scad` — a supported shape beside extruded `text`, in Liberation Sans, which ships with OpenSCAD.
- `UnsupportedImportShape.stl` — a small hand-written ASCII STL (a tetrahedron) beside `UnsupportedImport.scad`, for it to import.
- `UnsupportedImport.scad` — a supported shape beside an `import` of `UnsupportedImportShape.stl`.
- `UnsupportedNested.scad` — one unsupported operation nested inside a transform that holds supported children.

## Edge cases (`EdgeCases/`)

- `Empty.scad` — an empty file.
- `OnlyComments.scad` — comments and nothing else.

## Geometry engine

Variants and robustness cases for MeshBooleanKit, the native preview's engine
(built in `~Programming/3DBooleanRender`). That repo's `Tools/golden.sh` copies
the geometry fixtures, the ones above and these, into the engine's corpus with
OpenSCAD's STL for each. Each one varies one thing.

### Primitive variants (`Engine/PrimitiveVariants/`)

- `CubeCentered.scad` — `cube` with a scalar size and with a vector size, each with `center=true` and `center=false`.
- `SphereDiameter.scad` — `sphere(d=…)`.
- `SphereTinyRadius.scad` — a `sphere` with a radius below 0.000001.
- `ConeInverted.scad` — `cylinder` with `r1=0`.
- `PolyhedronQuads.scad` — a closed `polyhedron` with quad faces and one non-planar face.
- `SquareCentered.scad` — `square` with a vector size and `center=true`, extruded.
- `CircleDiameter.scad` — `circle(d=…)`, extruded.
- `PolygonHoles.scad` — `polygon` with `paths`: an outline and one hole, extruded.
- `PolygonNestedHoles.scad` — `polygon` with an outline, a hole, and an island inside the hole, extruded.

### Transform variants (`Engine/TransformVariants/`)

- `RotateAxisAngle.scad` — `rotate(a, v)` about a non-axis vector.
- `RotateRightAngles.scad` — `rotate` by exact multiples of 90°.
- `ScaleNegative.scad` — `scale` with one negative factor.
- `MirrorUnnormalized.scad` — `mirror` by a vector that isn't unit length.
- `MultmatrixHomogeneous.scad` — `multmatrix` whose bottom-right entry isn't 1.

### Extrusion variants (`Engine/ExtrusionVariants/`)

- `LinearExtrudeSlices.scad` — `linear_extrude` with `twist` and explicit `slices`.
- `LinearExtrudeCentered.scad` — `linear_extrude` with `center=true`.
- `RotateExtrudePartial.scad` — `rotate_extrude` with `angle` less than 360.

### Robustness (`Engine/Robustness/`)

- `FlushDifference.scad` — a cube minus a cylinder of exactly the same height.
- `TouchingFace.scad` — two cubes sharing a face.
- `Coincident.scad` — two identical cubes in the same place, unioned.
- `TouchingEdge.scad` — two cubes sharing only an edge.
- `TouchingVertex.scad` — two cubes sharing only a vertex.
- `NearlyFlatRoundTrip.scad` — a difference whose faces meet after `rotate(45) rotate(-45)`.
- `NearlyFlatOffsets.scad` — faces 1e-9, 1e-6 and 1e-4 apart.
- `NearlyFlatSkin.scad` — skins 1e-9, 1e-6 and 1e-4 thick, left over a notch whose cutter stops just below the top face.
- `ThinWall.scad` — a 0.01 mm shell made as the difference of two nearly equal solids.
- `ManyHoles.scad` — a plate minus a 20 × 20 grid of cylinders.

### Benchmark (`Engine/Benchmark/`)

- `BenchmarkComplex.scad` — one realistic part with many pieces and operations, e.g. a vented enclosure with screw bosses and a rotate-extruded rim.
