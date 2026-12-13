# Replacing an exported file through a remembered bookmark (`spike-export-bookmark`)

**Question:** can the sandboxed app, holding only a read-write
security-scoped bookmark to a file chosen in a save panel, replace that
file after a relaunch, and what happens once it was moved or deleted?

**Method:** Debug › Export Bookmark Spike (`ExportBookmarkSpike`), run from
Xcode on 2026-12-12, with no entitlement beyond
`com.apple.security.files.user-selected.read-write`. **Choose…** shows a
save panel, writes the file through its URL and keeps a read-write bookmark
(`.withSecurityScope`, no read-only option); **Write Again** resolves it,
opens its scope and replaces the file three ways: in place
(`Data.write`), atomically (`Data.write(options: .atomic)`) and with
`replaceItemAt` from the app's container, reading the bytes back after
each. The owner ran it on `~/Desktop/RelatedFileSpike/box.stl` (a folder
no grant covers), relaunching between Choose and Write Again (processes
52448 and 52477), then again after moving the file to the Trash, and once
more from a fresh Choose. How a bookmark resolves for a deleted or
replaced file was measured outside the sandbox with a plain bookmark,
since resolution is the same either way.

## Results

| Run | Resolved to | Stale | In place | Atomic | `replaceItemAt` |
|---|---|---|---|---|---|
| After a relaunch | the same file | no | ok | ok, new inode | ok, new inode |
| File moved to the Trash | `.Trash/box.stl` | yes | ok | ok | ok |
| Fresh Choose, then Write Again | the same file | **yes** | ok | ok | ok |

| Bookmark to a file that was… | Resolves | Same path | Stale |
|---|---|---|---|
| deleted for good | no: "The file doesn't exist" | — | — |
| deleted, then made again at its path | yes | yes | yes |
| replaced atomically | yes | yes | yes |

## What it shows

- **A read-write bookmark needs no new entitlement.** The 836–896-byte
  bookmark was made and resolved with only the user-selected read-write
  entitlement; `bookmarks.app-scope` wasn't needed.
- **The bookmark's scope allows a swap,** not only an overwrite in place:
  the atomic write and `replaceItemAt` both replaced the file, so an
  export can render first and replace the old file only with a complete one.
- **The bookmark follows the file wherever it goes, the Trash included,**
  and writes land there. A moved file has to be caught by comparing the
  resolved path with the one remembered.
- **Stale means nothing about where the file is:** an unmoved file came
  back stale, and an atomic replace makes the bookmark stale. The stale
  flag only says to make the bookmark again, which every export will do
  after its swap.
- **A file deleted for good fails to resolve,** and one made again at the
  same path resolves to it.
