# SCADEditor — Engineering constraints

- **The OpenSCAD parser is written in-house, in Swift.** No tree-sitter or other
  parser library. **Why:** the app is a public demonstration of engineering
  ability, and the parser is its centrepiece; adopting one would demonstrate
  only integration.
- **`import()`'s JSON is read by a reader of our own** that matches
  OpenSCAD's on every input, malformed ones included: the first value only,
  a repeated key's last value, no trailing commas. **Why:**
  `JSONSerialization` keeps a repeated key's first value, takes trailing
  commas and refuses trailing data, so a file would evaluate differently in
  the editor than in a render (decided 2026-12-10).
- **The parser and evaluator live in the app target**, with Swift's default
  `internal` access and `nonisolated` value types, tested by
  `SCADEditorTests`. **Why:** the app-hosted tests can run everything they
  need (`Spikes/GoldenInTests.md`), so a package would add only setup; keeping
  to `internal` leaves extraction into a package open for later.
- **One parser drives every language feature.** Coloring, folding, pairing,
  completion, refactoring, and scope warnings all read the same parse tree and
  scope resolution; none keeps its own lexer or regular expressions. A
  feature may keep a local tool for its own job, such as the live tokens that
  color and pair while typing, if it reads the same lexer's tokens or the same
  tree; it never keeps a lexer or patterns of its own. **Why:** two
  readings of the language drift apart, and a refactoring tool that disagrees
  with the colorer is wrong in one of them.
- **The parser builds a lossless tree:** every character of the source,
  spaces and comments included, belongs to a node, so the tree reprints the
  file exactly. It is generic (a node is a kind and its children, tokens or
  nodes) with typed views on top, the pattern Roslyn, rust-analyzer and
  SwiftSyntax use. The tree is never stored in the text storage. **Why:**
  refactorings edit source precisely, coloring and folding read comments from
  the same tree, and a value-type tree parses and tests off the main actor.
  Attributed text stores flat runs, which can't hold a nested tree.
- **Editor features show their results as display attributes in the text
  storage** (colors, the caret's bracket pair), set on the lines in view and
  a screen above and below them, and set again as lines near the view come
  into reach; never as TextKit 2 rendering attributes. Only display
  attributes are stored, never the tree, and setting them changes neither
  the text nor the undo history. **Why:** rendering attributes are validated
  once per fragment and no public call redraws them after a change
  (`Spikes/EditorNative.md`), while an attribute change in the text storage
  redraws; limiting it to near the view keeps the cost to what is seen. The
  screen either side is there because an attribute change on lines in view
  lays the viewport out again from its old anchor, and AppKit scrolls back
  to hold it: colored only once in view, a long file stalled near the top
  as it was scrolled up (`color-ahead`, decided 2026-11-28).
- **Scope resolution follows OpenSCAD's semantics exactly:** lexical scopes, the
  last assignment in a scope wins for the whole scope, and `$` variables are
  scoped by call, not by where they are written. **Why:** rename, extract,
  inline, and scope warnings are only correct if they resolve names the way
  OpenSCAD does.
- **A file is part of every name's and message's identity.** Positions,
  bindings, uses and diagnostics carry their file as well as their place, and
  `include` and `use` are resolved in scope resolution, which evaluation then
  follows, rather than by a by-name fallback. **Why:** a library's names and
  the document's would otherwise collide, rename across files
  (`refactor-cross-file`) needs exactly this, and one scope resolution keeps
  driving every feature.
- **OpenSCAD is the user's own install, run as a separate program** through its
  command-line tool; never bundled, linked, or copied into the app. **Why:**
  OpenSCAD is GPL. Distributing none of it keeps the App Store release and our
  own licence choice clear of it.
- **The first release supports exactly OpenSCAD 2026.10.31** and refuses any
  other version with a message naming the one it needs. **Why:** one version
  means one set of options and one error format to parse; broader support is
  later work (`openscad-version-compat`), and this rule leaves when it lands.
- **Renders use the experimental features OpenSCAD's own preferences
  enable**, read from its `org.openscad.OpenSCAD.plist` (`feature.<name>`
  keys) through a one-file grant the user gives in an open panel, kept as a
  read-only security-scoped bookmark, and passed as `--enable=<name>`. The
  file is read once as the app launches, never watched, so every window
  renders alike and a change in OpenSCAD applies at the next launch. Never
  a grant of the Preferences folder, never a temporary-exception
  entitlement, and no feature list of our own. `Tools/scad-batch`, which
  runs outside the sandbox, reads the same keys from the same file at each
  run and enables them the same way, so a batch renders as the app does.
  The editor follows a feature
  only once a leaf teaches it; until then it evaluates as stock OpenSCAD
  does and says which enabled features it doesn't follow, except those
  found to change nothing it shows (`Spikes/ExperimentalFeatures.md`),
  which a pin bump checks again. A fixture for a
  feature names it in a comment, `// features: import-function` (several
  separated by commas), and gets its expected results from OpenSCAD run
  with it: `golden.sh` and the customizer export enable what it names.
  **Why:** OpenSCAD's command line ignores its GUI's feature settings (an
  `object()` call echoes `undef` without `--enable=object-function`, `1`
  with it), so a file the owner's OpenSCAD renders would render empty here
  (Kitchen). Mirroring keeps one place to choose them, and a file renders
  as it does in OpenSCAD's GUI. The folder would expose every app's
  settings, and the entitlement risks review (decided 2026-12-10).
- **The supported-version list is built into the app at build time** from the
  merged compatibility reports; the app never fetches it. **Why:** no network
  access, and no fallback path for when a fetch fails. A newly supported version
  reaches users with the next app release.
- **Every edit goes through the text system and its undo manager, and one
  user action is one undo step.** A refactoring, an inserted bracket or a
  customizer drag changes the text through the text view as one grouped
  edit, never by writing the text storage directly; view state such as
  folding never enters undo. Each such leaf tests its undo against an
  `UndoManager`. **Why:** a rename that takes ten ⌘Zs, or an edit undo can't
  reach, breaks the user's trust in every other edit.
- **The app asks for other files only through folders the user grants**,
  each remembered as a read-only security-scoped bookmark. It asks when a
  `use` or `include` can't be read, starting the open panel at the lowest
  folder that holds both the document and the file, and onboarding offers,
  skippably, the folder the user's projects live in; it never asks for
  broad access (the home or Documents folder) up front. What macOS already lets it
  read (a folder once chosen in a panel) it reads without asking, and
  removing a grant only forgets it: macOS keeps the access a panel gave at
  least until the app quits, and the app can't take it back. **Why:** the sandbox grants only what
  the user opens, and OpenSCAD, running as the app's child, inherits that; in
  the owner's 466 models a third of references climb to a parent folder, so a
  grant of the document's own folder covers only half, while one grant of the
  project's folder covers it (`decide-file-access`).
- **A file named after the model beside it (`box.json` for `box.scad`)
  is reached through related file access,** never a folder grant: its
  extension is declared in `Info.plist` as a related item type by
  extension only, role `Editor`, `LSHandlerRank` `None`, and every read
  and write goes through an `NSFileCoordinator` for an `NSFilePresenter`
  whose primary item is the open model, registered only for the access.
  **Why:** it needs no dialog and no grant; role `None` is refused, and
  the rank keeps the app out of Finder's Open With; the access lasts only
  while the presenter is registered (`Spikes/RelatedFile.md`).
- **An exported model's file is remembered as a read-write
  security-scoped bookmark beside the path it was chosen at,** one per
  model, in the app's key-value storage: the only read-write bookmark the
  app keeps. An export uses it only while it resolves to that same path;
  a file moved (the Trash included) or deleted is chosen again in a save
  panel. The file is replaced atomically with a complete render, never
  written in place, and the bookmark is made again after each export.
  **Why:** the owner re-exports after every change, so asking each time
  is too much, and a save panel's one file is the narrowest grant there
  is; the bookmark follows a moved file into the Trash and turns stale on
  every atomic replace, so the path, not the stale flag, says whether the
  file is still where the user put it (`Spikes/ExportBookmark.md`).
- **The editor changes only the text a user action asks it to change.** A
  key or command may insert as much as it needs (a closing bracket, a
  completion's call with placeholders, a block wrapped around a statement,
  spaces for a Tab) when what it inserts follows predictably from that
  action, and one ⌘Z removes all of it. Nothing rewrites text the user
  didn't act on: no reformatting, reflow, hard wrap or padding to a column.
  Wrapping and tab width are display only. **Why:** in a code editor an
  edit the user didn't ask for can change what the model renders; an
  insertion that follows from the key or command used is one the user would
  have typed or chose, and a placeholder left unfilled is a name OpenSCAD
  and the editor both warn of, so it can't pass unnoticed. A list of
  exceptions to "never insert" grew with every useful feature; the rule is
  what those exceptions had in common (decided 2026-12-05).
- **Built-in parameter names are a table of our own, checked by OpenSCAD**
  wherever OpenSCAD checks them; nothing is copied from the OpenSCAD
  manual. A module's names and positions pass a test under the pinned
  OpenSCAD, which warns `variable "…" not specified as parameter` for a name
  it doesn't take and `argument "…" overrides positional argument` for a
  name given after its position is filled. A built-in function's names are
  ours alone: OpenSCAD ignores argument names on them, so only their number
  is checked, by its `number of parameters does not match` warning.
  **Why:** OpenSCAD publishes no signatures, the manual is CC BY-SA, and
  OpenSCAD as the oracle keeps the table true, as it does the fixtures.
- **Shortcuts are changed in macOS's App Shortcuts, never by the app.**
  Every command with a shortcut is a menu item, so App Shortcuts can rebind
  it; Settings shows the keys and opens System Settings, but keeps no
  shortcuts of its own. **Why:** macOS already rebinds a SwiftUI menu
  command (Inline set to ⌥⌘K there showed ⌥⌘K in the app's menu) and checks
  its conflicts; a second store would leave two places setting one key,
  each unseen from the other (decided 2026-11-29).
- **The model view is MeshViewKit, a shared public package** at
  `~Packages/MeshViewKit` (MIT, `Release: GitHub Public`), depended on by its
  GitHub URL; it reads STL into a `Double` mesh and shows it with RealityKit.
  It depends on no local library, so a mesh from `MeshBooleanKit` reaches it
  through the app. **Why:** SCADEditor, 3DBooleanRender's harness and Spru
  all need a model view, and Spru's is the one to build on; it is public
  because SCADEditor's source is, and a private dependency would leave the
  public project unbuildable (decided 2026-12-04).
- **Settings live in the app's key-value storage, never in a `.scad`
  file.** **Why:** files stay plain OpenSCAD, with nothing in them that
  only this editor understands.
- **The editor is native**, built on the AppKit text system, never a web editor
  in a `WKWebView`. Folding, pairing, and completion are built here. **Why:**
  precise control, and the work stays demonstrable Swift.
- **ModelBench renders the fixtures for visual checks; it doesn't set their
  expected results** unless the construct behaves the same without its
  experimental features (`lazy-union` changes how `for`, `if` and `let` merge
  their children). Expected results for the rest come from stock 2026.10.31
  (`spike-render-cli`, `compat-report`). **Why:** ModelBench always renders with
  the design standard's features on, while the app's expected results
  enable only the feature a fixture is for.
- **A value-only fixture carries its answer as `assert()` lines** (e.g.
  `assert(1 + 2 * 3 == 7);`), and ends with `cube(1);` so ModelBench renders it
  instead of skipping it as a library. Our evaluator must pass the same
  asserts. **Why:** OpenSCAD checks the answer itself, so it can't drift from
  what OpenSCAD does, and it lives in the file it describes.
- **A geometry fixture's answer is OpenSCAD's own output from stock
  2026.10.31:** its flattened CSG tree (`.csg`) for the evaluator and its mesh
  (`.stl`, or `.svg` for a 2D model) for the preview. `Golden/fixtures.txt` lists which fixtures get
  them and is committed. A shell run of `golden.sh` writes the answers into
  `Golden/`, ignored; the geometry tests, which run in the app's sandbox and
  can't write into the repo, regenerate them into the container when missing
  or stale, passing `golden.sh` the real home folder (`Spikes/GoldenInTests.md`). Where the pinned OpenSCAD isn't installed, a geometry test skips with
  a message naming the version it needs; it never passes silently.
  `~Programming/3DBooleanRender/Tools/golden.sh Golden` generates them;
  it is reused, never copied. **Why:** OpenSCAD is the oracle, and it is always
  installed where these tests run; the `.csg` tests the evaluator without mesh
  booleans; one script keeps the engine's corpus and ours from drifting; and
  generated files with render timings in them would churn the history.
- **An expected warning, error or deprecation is marked on its line** with a
  comment, `// expect: WARNING`, `// expect: ERROR` or `// expect: DEPRECATED`
  (OpenSCAD reports a deprecated name on every line that uses it, so each is
  marked); a message OpenSCAD gives no line
  is marked anywhere in the file with `// expect: WARNING (no line)`. The
  fixture is listed in `Golden/fixtures.txt` so `golden.sh` writes OpenSCAD's
  `.log`. The tests check
  that OpenSCAD's log and our editor report exactly the marked lines; a
  warning or error on an unmarked line is a failure. **Why:** the answer sits
  on the line it describes, and an unexpected message can't pass unnoticed.
- **The editor's own notes are a kind apart from OpenSCAD's messages.** A
  note OpenSCAD doesn't give (a shadowed variable) is a quieter marker of its
  own, never shown as a warning, and left out of the comparison with
  OpenSCAD's log; a fixture's notes are checked as an expectation passed to
  `FixtureRun`. **Why:** OpenSCAD's messages stay exactly OpenSCAD's, and a
  hint about style can't bury a real warning (decided 2026-11-28).
- **A rename keeps the file's meaning, with one exception:** renaming an
  overwritten assignment apart from its overwrite (`overwrite-rename-apart`)
  changes what its earlier uses mean, by design, so it shows those uses and
  asks before applying. **Why:** a refactoring that silently changes the
  model is the one thing it must never do; the user asked for this change,
  and seeing it first keeps it theirs (decided 2026-11-28).
- **What a fixture can't say about itself is an optional expectation passed
  to the shared fixture-run method**, in test code: for example, which
  definition a use of a name resolves to. Every run still checks what the file
  carries (it parses, its asserts pass, its geometry matches `Golden/`, its
  messages match its `// expect:` lines). The method is `FixtureRun` in
  `SCADEditorTests`. **Why:** fixtures stay plain OpenSCAD, and an expectation is typed
  code. An edit that leaves an expectation pointing at nothing fails at once,
  so keeping the answer apart from the file costs nothing silent.
- **A fixture's customizer answer is OpenSCAD's own reading of it**, its
  `--export-format=param` JSON, which the test (`CustomizerReaderTests`) has
  the pinned OpenSCAD write for every fixture and for each probe of
  `Spikes/CustomizerReading.md`, then compares with the editor's reading
  value by value (OpenSCAD writes numbers as floats). **Why:** OpenSCAD is the
  oracle here too, and checking every fixture, not only the customizer ones,
  shows the editor reads a plain file's parameters the way OpenSCAD does
  (`Spikes/CustomizerExport.md`). The export renders nothing, so it takes
  about 0.1 s a fixture where a `golden.sh` run takes minutes, and it doesn't
  wait on `golden.sh`'s geometry checks passing (decided 2026-12-06).
- **A batch render names each file after its set alone,** `<set>.<ext>`:
  `/`, `:` and control characters (line breaks included) become `-`, and
  everything else, spaces and non-ASCII, stays. Before anything renders,
  the whole batch is refused if two names would make one file (compared,
  after that replacement, as the default APFS volume compares them:
  canonically decomposed and fully case folded, so `ß` and `ss`, or `ǅ`
  and `ǆ`, are one file), a name is empty, starts with `.`, makes a file
  name over 255 bytes with its extension, holds a NUL, or the set file
  repeats a name. STL is written binary (`--export-format=binstl`)
  unless the user chooses ASCII. `batch-script` and `batch-naming` follow
  this one rule, and their tests require the same names. **Why:** OpenSCAD
  renders a wrong or ambiguous set as the defaults and exits 0
  (`Spikes/BatchCLI.md`), so a collision would silently overwrite one
  variant with another; names differing only by case are one file on the
  default APFS volume, measured on it rather than taken from a library
  (`iconv`'s decomposition corrupts emoji); a NUL can't be passed as an
  argument; a repeated name reads as its first value to OpenSCAD
  and its last to `jq`; a leading `.` hides the file in Finder, and
  shortening a long name could make a collision the check never saw; and
  binary STL is a third the size, is what the app
  reads, and is OpenSCAD's planned default (decided 2026-12-10).
