# Reading OpenSCAD's preferences through a one-file grant (`spike-features-grant`)

**Question:** can the sandboxed app keep reading OpenSCAD's preferences file,
`~/Library/Preferences/org.openscad.OpenSCAD.plist`, through a read-only
security-scoped bookmark the user grants once in an open panel, after
OpenSCAD rewrites the file and SCADEditor is relaunched?

**Method:** the durable grant (`OpenSCADFeatureAccess`, Settings › Editor ›
OpenSCAD's experimental features), run from Xcode on 2026-12-10 with
OpenSCAD 2026.10.31. The owner granted the file, unticked `roof` in
OpenSCAD's Preferences › Features and quit OpenSCAD; SCADEditor was then
relaunched. What it read came from its log; the file's inode from `stat`.

## Results

| Step | File's inode | Read by SCADEditor |
|---|---|---|
| Granted in the open panel | 235882948 | all nine features |
| `roof` unticked, OpenSCAD quit | 236817718 (replaced) | — |
| SCADEditor relaunched | 236817718 | eight, `roof` off |

## What it shows

- **OpenSCAD replaces its preferences file** rather than writing into it:
  the inode changed with the write.
- **The bookmark follows the replacement.** After the relaunch it resolved
  to the new file and the sandbox let it be read; it wasn't reported stale,
  so nothing needed rewriting.
- **Granting takes one click.** The open panel opened in the real
  Preferences folder with the file selected; the owner had only to confirm.
- **No entitlement and no folder grant are needed**: the open panel's grant
  of the one file is enough, as `ENGINEERING_LOCAL.md` requires.
- A list of features in one footnote was unreadable in Settings; each now
  has its own row.
