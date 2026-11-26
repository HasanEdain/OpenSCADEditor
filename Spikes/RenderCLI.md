# Spike — rendering through the user's OpenSCAD from the sandbox

**Question:** can the sandboxed app run the user's own OpenSCAD on a `.scad`
file, including one that uses `use`/`include`, and how long does each backend
take? (`spike-render-cli`, run 2026-11-25 on OpenSCAD 2026.10.31.)

**Answer: yes, with one hard limit.** OpenSCAD runs as a child of the app and
inherits its sandbox, so it reads only what the user has granted the app. A
file opened on its own can be rendered, but **a file it `use`s or `include`s is
unreadable unless the folder holding it was granted too.**

The harness is the spike window in `SCADEditor/Spike/`, over the types in
`SCADEditor/OpenSCAD/`; it logs each finding under the subsystem
`com.npcdevelopment.scadeditor`, category `spike`.

## Locating and checking OpenSCAD

- Chosen through an open panel as `/Applications/OpenSCAD.app`, saved as a
  read-only security-scoped bookmark (no bookmark entitlement needed), and
  **reopened from the bookmark after a relaunch** with no panel.
- The executable is `Contents/MacOS/OpenSCAD`; it ran with the bundle's
  security scope open. `--version` exited 0 and reported `2026.10.31`.
- It was not quarantined. A quarantined copy refuses to launch (ModelBench
  saw `EPERM`), and the sandbox can't clear the flag: it quarantines every file
  the app writes and won't let the app set or remove the attribute
  (`OpenSCADInstallTests`). Clearing it is the user's step, outside the app.

## Renders

| File | Grant | Backend | Result | Time |
|---|---|---|---|---|
| `HandWeights.scad` (a real model) | that file only | Manifold | STL written | 1.464 s |
| `HandWeights.scad` | that file only | CGAL | STL written | 2.270 s |
| `UseInclude/Use.scad` | that file only | Manifold | failed: `Can't open library file …/Library/Library.scad` | 0.158 s |
| `UseInclude/Use.scad` | that file only | CGAL | failed, same | 0.054 s |
| `UseInclude/Include.scad` | the `UseInclude` folder | Manifold | STL written | 0.107 s |
| `UseInclude/Include.scad` | the `UseInclude` folder | CGAL | STL written | 0.055 s |
| `UseInclude/Use.scad` | the `UseInclude` folder | Manifold | STL written | 0.054 s |
| `UseInclude/Use.scad` | the `UseInclude` folder | CGAL | STL written | 0.054 s |

With the library unreadable, OpenSCAD carries on: it warns, treats the
library's names as unknown, and here fails on the fixture's `assert`. A file
without an assert would render something else silently, so the app must treat
`Can't open library file` as a failure of the render, not a warning.

On the one real model, CGAL took about 1.5 times as long as Manifold; on the
small fixtures both are dominated by start-up (≈0.05–0.16 s).

## Other things it showed

- **OpenSCAD runs with the app's container as its working directory.** It
  printed a relative import path as `../../../../Documents/HasanCreates/…`,
  relative to the container. Inputs and outputs are passed as absolute paths,
  so nothing depends on it, but messages may name files relative to the
  container; error markers must map them back to the user's file.
- **Output can go in the app's temporary folder**, which the inherited sandbox
  can write.
- `CoffinShelf.scad` failed with `Unsupported file format while trying to
  import file …CoffinShelvesOutline.scad`: it calls `import()` on a `.scad`,
  which OpenSCAD doesn't support. A fault in that file, not the sandbox.

## What follows

- How the app gets access to the files a document `use`s and `include`s (and
  OpenSCAD's library folders) is a decision for before `editor-document`:
  opening a single file won't be enough.
- App-hosted tests also launch from the sandbox: `/bin/sh` ran from the test
  host (`ProcessRunnerTests`). Whether they can run `golden.sh`, in another
  repo and writing into this one, is `spike-golden-in-tests`'s question.
