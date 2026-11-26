# Fixtures to write

The `.scad` test fixtures for the parser, scope resolution, refactorings,
errors, and native preview. They are internal correctness checks, not
examples for users (those are `first-launch-examples` in `PLAN.md`): each is a
minimal input with one clear correct answer. They go in `Fixtures/` at the repo
root and ship under the project's licence. Check each off as it lands; when all
are done, this list folds into `author-fixtures` in `PLAN.md`.

Claude drafts each fixture from the OpenSCAD manual, written fresh: nothing is
copied from the manual's examples (CC BY-SA) or OpenSCAD's own tests (GPL).
Where the manual is unclear, Claude asks, and settles the answer by rendering
on 2026.10.31. The author reviews and approves each batch before it is
committed. The first fixtures, up to `CylinderDiameter.scad`, the author wrote
by hand.

Each entry says what the file must contain. Each file exercises one thing; a
simple second use is fine. Each heading names its folder in `Fixtures/`.
A library (a file that draws nothing at its top level) sits in a `Library/`
folder beside the fixtures that use it.

## Your examples (`Examples/`)

- [x] `examples` — the eight files from `SCAD_Examples`, copied into `Fixtures/`.

## Language

### Primitives (`Language/Primitives/`)

- [x] `Pyramid.scad` — a `cylinder` with `$fn=3` and a top radius of 0; also the mixed-argument fixture: named arguments followed by a positional `true`. In 2026.10.31 the `true` binds to `center` (the pyramid renders centred, 4 facets, no warnings).
- [x] `Cone.scad` — a `cylinder` with `r1=` and `r2=`; also the geometry engine's cone-to-a-point case (`r2=0`).
- [x] `Color.scad` — every argument form of `color()`: name, name with alpha, vector, vector with alpha, and hex (long and short, each with and without alpha).

### Transforms (`Language/Transforms/`)

- [x] `Translate.scad` — `translate` on a primitive.
- [x] `Rotate.scad` — `rotate` by a vector of angles on a primitive.
- [x] `Scale.scad` — `scale` by a vector on a primitive.
- [x] `Mirror.scad` — `mirror` on a primitive whose mirrored shape differs from the original (the pyramid, flipped apex-down).
- [x] `Multmatrix.scad` — `multmatrix` with an explicit 3×4 matrix on a primitive; also the geometry engine's shear case.
- [x] `NestedTransforms.scad` — one transform nested inside another, around a single primitive (e.g. `rotate` around a non-uniform `scale` around a cube); no modules or `color`.
- [x] `TransformOrder.scad` — the same two transforms nested in both orders, side by side, inline, separated by a `translate`, showing that order changes the result.

### Named arguments (`Language/NamedArguments/`)

- [x] `NamedCube.scad` — `cube(size=…, center=true)`, with a vector size.
- [x] `NamedCylinder.scad` — `cylinder(h=…, r=…)`.
- [x] `CylinderDiameter.scad` — `cylinder` with `d=`.

### Expressions (`Language/Expressions/`)

- [x] `Arithmetic.scad` — `+`, `-`, `*`, `/`, `%`, `^`, with expressions whose result depends on precedence and grouping.
- [x] `UnaryMinus.scad` — unary minus on a number, a variable, and a parenthesized expression.
- [x] `Comparisons.scad` — `<`, `<=`, `>`, `>=`, `==`, `!=`.
- [x] `Logic.scad` — `&&`, `||`, and `!`.
- [x] `Conditional.scad` — the `? :` conditional, including one nested inside another.
- [x] `Vectors.scad` — vector literals, including a nested vector.
- [x] `Indexing.scad` — indexing a vector, including a nested index (`v[1][0]`).
- [x] `Ranges.scad` — ranges `[a:b]` and `[a:step:b]`.

### Comments and strings (`Language/CommentsAndStrings/`)

- [x] `LineComments.scad` — `//` comments on their own lines and after code.
- [x] `BlockComments.scad` — `/* */` comments, one spanning several lines and one inside a line of code.
- [x] `CommentPunctuation.scad` — comments containing braces and quotes.
- [x] `StringEscapes.scad` — strings with escapes (`\"`, `\\`, `\n`, `\t`, `\r`, and `\x`, `\u`, `\U` with hex digits).
- [x] `NonASCIIStrings.scad` — a string with an accented letter and one with an emoji.

### Modules (`Language/Modules/`)

- [x] `Module.scad` — a module with parameters, called.
- [x] `ModuleBeforeDefinition.scad` — a module called above the line that defines it.
- [x] `ModuleDefaults.scad` — a module with default parameter values, called with and without them.
- [x] `Children.scad` — a module that uses `children()`.
- [x] `ModuleCallsModule.scad` — a module that calls another.

### Functions (`Language/Functions/`)

- [x] `Function.scad` — a function, used in a shape's arguments.
- [x] `RecursiveFunction.scad` — a recursive function.
- [x] `Let.scad` — `let()` in a function and in an expression; also the `let` scope case: a `let` binding shadowing a same-named outer variable only inside the `let`.
- [x] `ListComprehension.scad` — a list comprehension.

### Control (`Language/Control/`)

- [x] `ForRange.scad` — `for` over a range.
- [x] `ForList.scad` — `for` over a list.
- [x] `NestedFor.scad` — a `for` inside a `for`.
- [x] `IntersectionFor.scad` — `intersection_for`.
- [x] `IfElse.scad` — `if`/`else`.

### Extrusions (`Language/Extrusions/`)

- [x] `Square.scad` — `square`.
- [x] `Circle.scad` — `circle`.
- [x] `Polygon.scad` — `polygon` with explicit points.
- [x] `LinearExtrudeTwist.scad` — `linear_extrude` with `twist`.
- [x] `LinearExtrudeScale.scad` — `linear_extrude` with `scale`.
- [x] `RotateExtrude.scad` — `rotate_extrude`.

### Polyhedron (`Language/Polyhedron/`)

- [x] `Polyhedron.scad` — one `polyhedron` with explicit points and faces.

### Use and include (`Language/UseInclude/`)

- [x] `Library/Library.scad` — a library in its own folder: a module, a function, a variable, and an `echo`, and nothing that draws.
- [x] `Use.scad` — `use <Library/Library.scad>`, calling the module; the library's variable and `echo` are not brought in.
- [x] `Include.scad` — `include <Library/Library.scad>`, calling the module; the library's variable and `echo` are brought in.

### Customizer (`Language/Customizer/`)

- [x] `CustomizerRange.scad` — sliders: `// [max]`, `// [min:max]` and `// [min:step:max]`, with a negative minimum and a fractional step.
- [x] `CustomizerDropdown.scad` — dropdowns of plain numbers, plain strings, and labelled values (`// [1:Small, 2:Medium]`).
- [x] `CustomizerSections.scad` — parameters in `/* [Section] */` groups, a caption, a `[Hidden]` section, and a variable after the first module, which isn't a parameter.

### Facets (`Language/Facets/`)

- [x] `FacetCount.scad` — `$fn` varied on small and large cylinders and spheres.
- [x] `FacetCountLow.scad` — `$fn=3` and `$fn=5` on a cylinder and a sphere, and `$fn=2`, below the minimum, on a cylinder.
- [x] `FacetAngle.scad` — `$fa` varied on small and large cylinders and spheres, with `$fs` tiny so `$fa` decides.
- [x] `FacetSize.scad` — `$fs` varied on small and large cylinders and spheres, with `$fa` tiny so `$fs` decides.

## Scope (`Scope/`)

- [x] `ShadowParameter.scad` — a top-level variable and a module parameter with the same name, each used.
- [x] `LastAssignmentWins.scad` — `x = 1; assert(x == 2); x = 2;` at top level, with OpenSCAD's overwrite warning marked `// expect:`.
- [x] `LastAssignmentWinsModule.scad` — the same pattern inside a module, with its warning marked.
- [x] `DollarOverride.scad` — `$fn` set at top level, overridden in a call (`part($fn=8)`), and read inside a module that doesn't take it as a parameter.
- [x] `CustomDollar.scad` — a custom `$` variable, set in a call and read inside the module.
- [x] `IfScope.scad` — a variable assigned inside `if`, with a same-named variable outside.
- [x] `ForScope.scad` — a variable assigned inside `for`, with a same-named variable outside.
- [x] `ModuleScope.scad` — a variable assigned inside a module body, with a same-named variable outside.

## Refactoring (`Refactoring/`)

- [x] `ExtractTarget.scad` — an expression repeated enough to extract into a module.
- [x] `InlineTarget.scad` — a variable used once, to inline.
- [x] `InlineShadowed.scad` — a variable whose inlining would change meaning, because its expression uses a name shadowed where it's used.

## Errors (`Errors/`)

- [x] `SyntaxError.scad` — one missing semicolon.
- [x] `UndefinedModule.scad` — a call to a module that doesn't exist.
- [x] `UndefinedVariable.scad` — a use of an undefined variable.

## Native preview boundary (`NativePreview/`)

- [x] `UnsupportedMinkowski.scad` — a supported shape beside a `minkowski`.
- [x] `UnsupportedHull.scad` — a supported shape beside a `hull`.
- [x] `UnsupportedOffset.scad` — a supported shape beside an extruded `offset`.
- [x] `UnsupportedText.scad` — a supported shape beside extruded `text`, in Liberation Sans, which ships with OpenSCAD.
- [x] `UnsupportedImportShape.stl` — a small hand-written ASCII STL (a tetrahedron) beside `UnsupportedImport.scad`, for it to import.
- [x] `UnsupportedImport.scad` — a supported shape beside an `import` of `UnsupportedImportShape.stl`.
- [x] `UnsupportedNested.scad` — one unsupported operation nested inside a transform that holds supported children.

## Edge cases (`EdgeCases/`)

- [x] `Empty.scad` — an empty file.
- [x] `OnlyComments.scad` — comments and nothing else.

## Geometry engine

Variants and robustness cases for MeshBooleanKit, the native preview's engine
(built in `~Programming/3DBooleanRender`). That repo's `Tools/golden.sh` copies
the geometry fixtures, the ones above and these, into the engine's corpus with
OpenSCAD's STL for each. Each one varies one thing.

### Primitive variants (`Engine/PrimitiveVariants/`)

- [x] `CubeCentered.scad` — `cube` with a scalar size and with a vector size, each with `center=true` and `center=false`.
- [x] `SphereDiameter.scad` — `sphere(d=…)`.
- [x] `SphereTinyRadius.scad` — a `sphere` with a radius below 0.000001.
- [x] `ConeInverted.scad` — `cylinder` with `r1=0`.
- [x] `PolyhedronQuads.scad` — a closed `polyhedron` with quad faces and one non-planar face.
- [x] `SquareCentered.scad` — `square` with a vector size and `center=true`, extruded.
- [x] `CircleDiameter.scad` — `circle(d=…)`, extruded.
- [x] `PolygonHoles.scad` — `polygon` with `paths`: an outline and one hole, extruded.
- [x] `PolygonNestedHoles.scad` — `polygon` with an outline, a hole, and an island inside the hole, extruded.

### Transform variants (`Engine/TransformVariants/`)

- [x] `RotateAxisAngle.scad` — `rotate(a, v)` about a non-axis vector.
- [x] `RotateRightAngles.scad` — `rotate` by exact multiples of 90°.
- [x] `ScaleNegative.scad` — `scale` with one negative factor.
- [x] `MirrorUnnormalized.scad` — `mirror` by a vector that isn't unit length.
- [x] `MultmatrixHomogeneous.scad` — `multmatrix` whose bottom-right entry isn't 1.

### Extrusion variants (`Engine/ExtrusionVariants/`)

- [x] `LinearExtrudeSlices.scad` — `linear_extrude` with `twist` and explicit `slices`.
- [x] `LinearExtrudeCentered.scad` — `linear_extrude` with `center=true`.
- [x] `RotateExtrudePartial.scad` — `rotate_extrude` with `angle` less than 360.

### Robustness (`Engine/Robustness/`)

- [x] `FlushDifference.scad` — a cube minus a cylinder of exactly the same height.
- [x] `TouchingFace.scad` — two cubes sharing a face.
- [x] `Coincident.scad` — two identical cubes in the same place, unioned.
- [x] `TouchingEdge.scad` — two cubes sharing only an edge.
- [x] `TouchingVertex.scad` — two cubes sharing only a vertex.
- [x] `NearlyFlatRoundTrip.scad` — a difference whose faces meet after `rotate(45) rotate(-45)`.
- [x] `NearlyFlatOffsets.scad` — faces 1e-9, 1e-6 and 1e-4 apart.
- [x] `ThinWall.scad` — a 0.01 mm shell made as the difference of two nearly equal solids.
- [x] `ManyHoles.scad` — a plate minus a 20 × 20 grid of cylinders.

### Benchmark (`Engine/Benchmark/`)

- [x] `BenchmarkComplex.scad` — one realistic part with many pieces and operations, e.g. a vented enclosure with screw bosses and a rotate-extruded rim.
