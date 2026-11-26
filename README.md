# SCADEditor

Release: App Store

A Mac editor for OpenSCAD, built for writing models by hand and for teaching
them. It understands the language rather than just coloring it: it knows which
variable a name refers to, so completion, folding, and refactoring all follow
OpenSCAD's own scope rules. Your model renders beside the code, and errors
show up on the lines that caused them.

SCADEditor is free and open source; the About window links to its source.
The code is under the MIT licence (`LICENSE`); the test models in `Fixtures/`
are dedicated to the public domain under CC0 (`Fixtures/LICENSE`).

## Major features

| Feature | Introduced | Changed | State a shot captures | Reached by |
| --- | --- | --- | --- | --- |
| Syntax coloring, with a projector-friendly presentation mode for classes | Planned | | | |
| Code folding and bracket pairing | Planned | | | |
| Completion that knows your variables, modules, and the built-ins | Planned | | | |
| Refactoring: rename, extract into a module or function, inline a variable | Planned | | | |
| Warnings where a name's meaning changes with scope | Planned | | | |
| Live 3D view of the model | Planned | | | |
| Errors shown on their lines | Planned | | | |
| Customizer parameters as native controls | Planned | | | |
| Instant native preview of core shapes, no OpenSCAD needed | Planned | | | |

## Getting started

The first launch opens an editor holding a small set of example models, with
comments linking to the OpenSCAD cheat sheet and other resources. Editing needs
nothing else installed.

Full rendering uses OpenSCAD 2026.10.31, installed separately. The first time
you press Render, SCADEditor asks where OpenSCAD is installed, or links you to
where to download it.

Have a different OpenSCAD version? SCADEditor can test it and produce a
compatibility report. Submit it as a pull request on GitHub; once merged, it
appears in the project's compatibility table, and a passing version joins the
supported list for everyone.

## Native preview

SCADEditor previews the core of the language itself — basic shapes,
transforms, extrusions, and booleans — instantly, with no OpenSCAD needed. Code
the preview can't show is colored, and each colored line leads you to the
operation that caused it. When your work needs OpenSCAD's advanced
features, a toggle at the top of the editor turns local rendering off until you
turn it back on. A diff compares the preview
with OpenSCAD's render, so you can see where they differ.

## Scope-aware editing

In OpenSCAD the same name can mean different things in different places. A
module parameter hides an outer variable of the same name, a later assignment
overrides an earlier one for its whole scope, and `$` variables such as `$fn`
pass into the modules you call. SCADEditor follows these rules:

- **Rename** changes a variable and only the uses that really refer to it.
- **Scope warnings** point out where a name's meaning changes, and offer to
  rename one of them so the code says what you meant.
- **Extract** and **inline** refuse a change that would alter what your model
  means.

Every change, a refactoring or a slider drag included, undoes in a single step.
