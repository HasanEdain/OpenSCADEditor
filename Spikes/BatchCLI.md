# Spike — rendering parameter sets from the command line

**Question:** on OpenSCAD 2026.10.31, does `-p <sets.json> -P <name>` render
one named set from a file of several; how is the export format chosen; and
what can a script on stock macOS use to list a set file's names?
(`spike-batch-cli`, 2026-12-10)

**Answer:** yes, but every way of naming the wrong set fails silently; the
format follows `-o`'s extension unless `--export-format` overrides it; and
`/usr/bin/jq`, which ships with macOS, lists the names in the file's order.

## The probe

`box.scad`, the customizer fixture `CustomizerDropdown.scad` cut down, with
an `echo` of its parameters:

```openscad
teeth = 12; // [8, 12, 16]
finish = "matte"; // [matte, gloss]
size = 2; // [1:Small, 2:Medium, 3:Large]
echo(teeth = teeth, finish = finish, size = size);
cube(size * 5);
```

and a set file in the format OpenSCAD's customizer saves:

```json
{
    "fileFormatVersion": "1",
    "parameterSets": {
        "small": { "teeth": "8", "finish": "gloss", "size": "1" },
        "1/8in": { "size": "3" },
        "Grande café": { "teeth": "16" },
        "numbers": { "teeth": 16, "size": 3 },
        "Small": { "size": "3" }
    }
}
```

None of the owner's models has a set file yet, so this one was written by
hand.

## `-p` and `-P`

| Run | Echo | Exit |
|---|---|---|
| `-P small` | `teeth = 8, finish = "gloss", size = 1` | 0 |
| `-P "1/8in"` | `size = 3`, the rest defaults | 0 |
| `-P "Grande café"` | `teeth = 16` | 0 |
| `-P numbers` (values as JSON numbers) | `teeth = 16, size = 3` | 0 |
| `-P Small` | `size = 3`: a different set from `small` | 0 |
| `-P v1.2`, `-P "a⏎b"` (newline in the name) | their sets | 0 |
| `-P nosuch` | defaults, no message | 0 |
| `-P ""` (a set named `""` exists) | defaults: not applied | 0 |
| `-p` without `-P`, or `-P` without `-p` | defaults, no message | 0 |
| `-p missing.json` | `ERROR: Cannot open Parameter Set 'missing.json' for reading`, then defaults | 0 |
| `-p` of malformed JSON | `ERROR: Cannot open Parameter Set '…': … expected key string`, then defaults | 0 |
| a value of the wrong type (`teeth: "abc"`) | that parameter's default, no message | 0 |
| a parameter the file doesn't have | ignored, no message | 0 |
| a set name given twice in the file | the **first** one's values | 0 |

- **A set renders what it names and keeps the file's defaults for the rest.**
  Values may be strings (as the GUI writes them) or JSON numbers.
- **Names are matched exactly:** case-sensitive, any characters, `/`, `.`,
  spaces, non-ASCII and newlines included.
- **Every failure renders the defaults and exits 0.** A wrong name, a missing
  or malformed file, or a bad value gives a model, not an error; only the two
  file errors print anything. A caller must check a name exists itself, and
  can't trust the exit status to say a set was applied.

## The export format

| Run | Written | Exit |
|---|---|---|
| `-o a.stl` | ASCII STL (1,497 bytes) | 0 |
| `-o a.STL` | ASCII STL: the extension is read case-insensitively | 0 |
| `-o a.3mf` | 3MF | 0 |
| `-o a.off` | OFF | 0 |
| `-o a` | `Invalid suffix . Either add a valid suffix or specify one using the --export-format option.` | 1 |
| `-o a.foo` | `Invalid suffix foo. …` | 1 |
| `--export-format=binstl -o a.stl` | binary STL (684 bytes) | 0 |
| `--export-format=asciistl -o a.stl` | ASCII STL | 0 |
| `--export-format=3mf -o a.stl` | 3MF, in a file named `.stl` | 0 |
| `--export-format=stl -o a.3mf` | ASCII STL, in a file named `.3mf` | 0 |
| `--export-format=binstl -o a` | binary STL, no extension needed | 0 |

- **`-o`'s extension chooses the format**, and `.stl` means ASCII.
  `--export-format` overrides the extension entirely, so a script that sets it
  must also name the file to match. OpenSCAD's `--help` says ASCII is the
  current STL default and binary is planned as the future one, so scripts
  should name `asciistl` or `binstl` rather than rely on `stl`.
- **The GUI has a menu item per format** (File › Export, ASCII and binary STL
  apart), and its toolbar's Export button uses a preference
  (`advanced.toolbarExport3D`; the owner's is `asciistl`). Neither reaches the
  command line.
- **The command line ignores the GUI's export settings, as it does the
  experimental features.** A 3MF from `-o` carries only `Application`,
  `CreationDate` and `Title` metadata, none of the designer, description or
  copyright the owner's preferences (`export-3mf.*`) set, and its
  `material-type` defaults to `basematerial` where the owner's GUI uses
  `color`. Each is settable with `-O export-3mf/<key>=<value>`;
  `--help-export` lists them.

## Listing a set file's names

| Tool | On stock macOS | Order | A repeated name | Malformed file | A name with a newline |
|---|---|---|---|---|---|
| `/usr/bin/jq -r '.parameterSets \| keys_unsorted[]'` | yes (`jq-1.7.1-apple`, in the system volume) | the file's | the **last** value | exit 5, a parse error | split across lines; `--raw-output0` separates by NUL instead |
| `plutil -extract parameterSets raw -o - f.json` | yes | sorted | the last value | exit 1 | split across lines |
| `osascript -l JavaScript` (`JSON.parse`) | yes | the file's | the last value | exit 1 | split across lines unless the script joins otherwise |
| `python3` | no: `/usr/local/bin/python3` is a separate install | | | | |

- **`jq` is the plainest choice:** one line, the file's order, NUL-separated
  output for any name, and a non-zero exit on a malformed file. The app's
  deployment target is macOS 27.2, so it is always there where the app runs.
- **A repeated set name reads differently:** every listing tool keeps the
  last value, OpenSCAD the first. A set file with one is ambiguous, so it
  can't be rendered faithfully under either reading.
- `plutil`'s key paths are split at `.`, so it can't extract a set named
  `v1.2` by name; listing doesn't need to.

## What the next leaves face

For `decide-batch-output` and `batch-script`, as findings, not decisions:

- Names that differ only by case (`small`, `Small`) are two sets but one file
  on the default case-insensitive APFS volume.
- Names may hold `/`, newlines, an empty string and non-ASCII, none of which
  can be a file name as it stands.
- OpenSCAD can't be trusted to refuse a wrong name, file or value, so a script
  checks names against the file itself before it runs anything.
- STL needs an explicit `asciistl` or `binstl`, and a 3MF gets none of the
  GUI's metadata unless passed with `-O`.
