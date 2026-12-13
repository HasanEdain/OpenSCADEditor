# Writing beside the model through related file access (`spike-related-file`)

**Question:** can the sandboxed app write and read `box.json` beside the
`box.scad` the user opened, with no folder granted, by declaring `json` a
related item type (`NSIsRelatedItemType`) and coordinating through an
`NSFilePresenter` whose primary item is the model? The same was asked of
`box.stl`, then the plan for Export STL.

**Method:** Debug › Related File Spike (`RelatedFileSpike`), run from Xcode
on 2026-12-12 with OpenSCAD 2026.10.31, on `~/Desktop/RelatedFileSpike/box.scad`
(a folder no grant covers) opened from Finder, and once on a model macOS
reopened at launch. Each run tries, in order: a plain write of `box.json`
with no presenter (the control, which must fail or the run proves nothing);
a coordinated write and read of `box.json`; a plain read after the
presenter is removed; an STL OpenSCAD rendered to a temporary file moved
into place as `box.stl`, then replaced with `replaceItemAt`; and OpenSCAD
told to write `box.stl` itself. Only `Info.plist`'s declarations of the two
related types changed between runs. Finder's Open With list came from
`NSWorkspace.urlsForApplications(toOpen:)`.

## Results

| Run | Declared by | Role | `LSHandlerRank` | Coordinated `box.json` | `box.stl` moved, replaced | In Open With |
|---|---|---|---|---|---|---|
| 1 (reopened at launch) | type identifiers and extensions | `None` | — | refused | refused | — |
| 2 | type identifiers and extensions | `None` | — | refused | refused | — |
| 3 | extensions only | `Editor` | — | written, read back | yes, inode changed | (not checked) |
| 4 | extensions only | `None` | — | refused | refused | — |
| 5 | extensions only | `Editor` | `None` | written, read back | yes, inode changed | no |

In every run the control write was refused, a plain read after the
presenter was removed was refused, and OpenSCAD, told to write `box.stl`
itself, **exited 0 and wrote nothing**.

## What it shows

- **Related file access works, with role `Editor`.** Role `None` is
  refused, with or without type identifiers. Whether the type identifiers
  also break it under `Editor` wasn't tried; declaring by extension, as the
  related item is matched by name, is what passed.
- **`LSHandlerRank` `None` keeps the app out of Open With** while leaving
  the access in place, so declaring the role costs nothing the user sees.
- **Access lasts only while the presenter is registered,** and only
  through its coordinator: every read and write of a related file goes
  through `NSFileCoordinator` with the presenter added.
- **A swap is allowed:** `replaceItemAt` from the app's container replaced
  `box.stl`, so a related file can be replaced atomically.
- **OpenSCAD, the app's child, gets none of it.** It reports success when
  the sandbox stops its write, so the app always renders to its own
  container and places the file itself, checking the file is there.
- **No dialog appears**: the access comes from the declaration alone.

Export STL chose a save panel instead (`export-model`), so only `json` is
declared a related type; the `stl` probes of the harness now fail by design.
