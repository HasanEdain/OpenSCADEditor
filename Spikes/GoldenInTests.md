# Spike — regenerating geometry answers from the tests

**Question:** which kind of test target can launch `golden.sh` (and so
OpenSCAD) to regenerate `Golden/` answers: app-hosted unit tests, a host-less
bundle, or a local Swift package's tests? (`spike-golden-in-tests`,
2026-11-26.)

**Answer: the app-hosted tests can,** with two conditions. They run inside the
app's sandbox, which in Xcode's test runs lets them read the repo and the
sibling `3DBooleanRender` repo but not write into the repo. So `golden.sh`
runs, but writes its answers inside the container, and it must be told the
real home folder. A Swift package was not needed.

## What an app-hosted test could do

Measured from `SCADEditorTests`, hosted in the sandboxed app:

| Step | Result |
|---|---|
| Read `Golden/fixtures.txt` in this repo | ok |
| Read `3DBooleanRender/Tools/golden.sh` | ok |
| Write a file into `Golden/` | **denied** |
| Run `golden.sh` as is | failed: `can't read the pin from …/Containers/<app>/Data/Developer/…/OpenSCAD.md` |
| Run `golden.sh` with `HOME` set to the real home, answers into the container's temporary folder | **pass**: `Examples/Cube` stl, cgal, csg and param all pass, 0.6 s |

- **`$HOME` inside the sandbox is the container**, so `golden.sh`'s
  `$HOME/Developer/…` paths point nowhere. The real home comes from
  `getpwuid(getuid())`, which the sandbox still reports truthfully; the test
  ran `HOME="<real home>" /bin/zsh golden.sh <corpus> <fixtures>` through
  `/bin/sh -c`.
- OpenSCAD in `/Applications` runs from the test host, as it does from the app
  (`Spikes/RenderCLI.md`).
- The reads succeeded in Xcode's test runs. A test run is the only place these
  tests run, so that is enough; the shipped app gets no such access.

## What follows

- **Where answers live in a test run:** the tests regenerate them into the
  container (for example `FileManager.temporaryDirectory/Golden`), never into
  the repo's `Golden/`, which only a run of `golden.sh` from a shell fills.
  `Golden/fixtures.txt` in the repo stays the list both read.
- **Where the parser and evaluator live:** nothing forces a package; the app
  target and its hosted tests are enough.
