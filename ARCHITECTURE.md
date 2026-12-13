# SCADEditor — Architecture

A macOS-only app, sandboxed, with a Swift Testing target (`SCADEditorTests`)
hosted in it. Engineering rules that bind future code are in
`ENGINEERING_LOCAL.md`.

Does not use: shotkit — a private package; the public repository must build without it.

## Source text (`SCADEditor/Language/`)

- **`SourceText`**: a file's text with the conversions between UTF-8 offsets
  (**`SourceOffset`**, the parser's unit), UTF-16 offsets (TextKit's
  `NSRange`) and **`SourcePosition`** (line and column from 1; the column
  counts Unicode scalars). Each line's start is cached in both units at
  `init`; a conversion is a binary search and a walk within the line. An
  offset inside a multi-byte character, or between the halves of a surrogate
  pair, converts to `nil`. **`SourceRange`** is half-open and can't run
  backwards.
- **A file is part of identity** (`ENGINEERING_LOCAL.md`). A `SourceText`
  carries its **`SourceFileID`**: the standardized path, or `.unsaved` for a
  document not yet saved; `name` is the file name OpenSCAD's messages give. A
  **`FileRange`** is a file and a `SourceRange`: bindings (`location`), uses
  (`location`), `NameUse.Resolution.binding`, assignment groups, the
  resolver's and the evaluator's frames are all keyed by it, so the same
  place in two files is two places. Every **`Diagnostic`** carries its
  `file`, which must be given.
- A line ends at `\n`, and a `\r` before it belongs to the line ending; a
  lone `\r` is ordinary text. Checked against OpenSCAD 2026.10.31: an error
  after a lone `\r` is reported on the same line, after `\r\n` on the next.

## Lexer (`SCADEditor/Language/`)

- **`Lexer.tokens(in:)`** splits a `SourceText` into **`Token`**s (a
  **`TokenKind`** and a `SourceRange`) that, end to end, are the source:
  spaces and comments are kept as trivia. It never fails; what it can't read
  becomes an error token (`unterminatedString`, `unterminatedComment`,
  `unknown`).
- The rules match OpenSCAD 2026.10.31, checked by running it (the symbols
  include the bitwise `&`, `|`, `<<`, `>>`, `~`):
  - **A number and a name are matched at the same place; the longer wins, a
    number winning a tie.** So `0xFF`, `1e3`, `1.`, `.5` are numbers, and
    `2abc`, `1e`, `0x`, `0Xff`, `1e3e` are names (OpenSCAD deprecates names
    starting with a digit). Hexadecimal takes a lower-case `x` only.
  - A name is ASCII letters, digits and `_`, and Unicode letters (`é`); an
    emoji is part of no token outside a string.
  - **`Keyword`**: `module function if else for let assert echo each true
    false undef use include` are reserved; `intersection_for` is a name.
  - `$` names, `$` alone included, are `specialVariable`.
  - **`Symbol`**: two-character operators are tried before one-character
    ones. Block comments don't nest; a comment separates tokens (`1/**/2` is
    two numbers).
  - After `use` or `include`, `<…>` on one line is a single `importPath`.
- It makes nothing per token: a symbol is found by its first byte
  (`Symbol.startingWith`, two-byte forms first) and a keyword straight from
  the name's bytes (`Keyword.matching`), never through a string. Making an
  array per symbol tried and a string per name had cost 71 of its 75 ms on
  BOSL2's `gears.scad`; it takes 4 ms (`analysis-speed`).

## Syntax tree (`SCADEditor/Language/`)

- **Generic and lossless**, as Roslyn, rust-analyzer and SwiftSyntax build
  theirs: a **`SyntaxNode`** is a **`SyntaxKind`** and its children, each a
  **`SyntaxElement`** (a `Token`, trivia included, or a node). Typed views,
  added as each construct is parsed, read the nodes of their kind.
- **A node's children are contiguous**: its initializer refuses children with
  a gap, out of order, or none, so a node covers its range exactly. A
  *missing* node (`init(missing:at:)`) has no children and an empty range
  where the absent thing would be, e.g. the expression in `x = ;`.
- **`SyntaxTree`** pairs the `SourceText` with the root (`sourceFile`);
  `reprinted` concatenates the tokens, and `isLossless` checks it equals the
  source. `SyntaxTree.flat` makes the unstructured tree (every token a child
  of the root) that the parser refines.
- `innermost(containing:)` finds the deepest node at an offset (for the
  editor); `walk` visits nodes parents first.

## Parser (`SCADEditor/Language/`)

- **`Parser`**: recursive descent over the lexer's tokens, building the
  lossless tree. **Trivia rule:** a parse function starts at a significant
  token and its caller takes the trivia before it, so a node's range starts at
  its first real token and trailing trivia belongs to the parent. Whatever is
  absent becomes a *missing* node and nothing is consumed, so parsing always
  ends and stays lossless; `rest()` keeps leftover tokens in an `error` node.
- **A module's body**, as OpenSCAD 2026.10.31 has it (probed): any
  statement but `use`, so `module m() x = 1;` and `module a() module b()
  cube(1);` are definitions, where an `if`'s or a call's child is only a
  call or a block; and at the very end of the file the body may be left
  off, an empty module (`module m()`, but not `{ module m() }`). A body that
  is an assignment, a definition or an `include` runs as a scope of one in
  the module's frame (`SyntaxNode.runsAsScope`), in scope resolution and
  evaluation alike (`ModuleWithoutBody.scad`, `ModuleBodyDefinition.scad`).
- **Expressions**, with OpenSCAD 2026.10.31's precedence, checked by running
  it (loosest first): `?:` · `||` · `&&` · `==` `!=` · `<` `<=` `>` `>=` ·
  `|` · `&` · `<<` `>>` · `+` `-` · `*` `/` `%` · prefix `-` `+` `!` `~` ·
  `^` · call `f(…)`, index `v[…]`, member `v.x`. Binary operators group left
  to right (so `1 < 2 < 3` compares a bool with a number, as OpenSCAD does);
  `^` and `?:` group right to left. Unlike C, the bitwise operators bind
  tighter than comparisons. `^` binds tighter than prefix operators, so
  `-x^2` is `-(x^2)` and `~2^2` is `~(2^2)`; its right side may be prefixed
  (`2 ^ -1`).
- Also: vectors (trailing comma allowed), ranges `[a:b]` and `[a:step:b]`,
  arguments (positional or `name = value`), function literals
  `function(x, y = 2) …`, and `let(…)`, `assert(…)`, `echo(…)` before an
  expression.
- **Statements** (`Parser.parse` for a whole file), as OpenSCAD 2026.10.31
  accepts them, checked by running it: assignments; `module` and `function`
  definitions (modules may nest); `use <…>` and `include <…>`, with or
  without a `;`; module calls; `if`/`else`; `for`, `let`, `assert`, `echo` as
  statements; the modifiers `!` `#` `%` `*`; blocks and empty statements. A
  call's or `if`'s child is `;`, a block or another call: an assignment can't
  be an unbraced child (`if (c) x = 1;` is refused). Statement-level `for`
  takes bindings only; the C-style form exists only in comprehensions.
- **List comprehensions**: `for (…)`, C-style `for (init; condition; update)`,
  `if … else`, `each`, `let (…)`, and a parenthesized generator `(for …)`.
- **Progress:** a statement that consumes nothing is taken as one `error`
  token, so a file always parses to the end.
- Typed views so far: **`BinaryExpression`** (left, operator, right) and
  **`UnaryExpression`** (operator, operand).

## Errors (`SCADEditor/Language/`)

- **`SyntaxTree.diagnostics`** lists each problem as a **`Diagnostic`**:
  OpenSCAD's message, the `range` to mark, and the `line` OpenSCAD reports.
  OpenSCAD stops at its first error, so the first diagnostic is the one it
  reports; the rest come from our recovery, so the editor can show more.
- **Where OpenSCAD 2026.10.31 reports**, checked by running it:
  - A syntax error is on the line of the first token it can't accept, the
    *next* significant token after the failure: `x = 1` then `cube(x);` is
    blamed on `cube`'s line. At the end of the file it is one line past the
    last (`lineCount + 1`).
  - An unterminated string or comment is two lines past the last
    (`lineCount + 2`), wherever it opened. Its message is `Unterminated
    string` or `Unterminated comment`.
  - A character that starts no token is a `syntax error` on its line if it is
    ASCII (`@`, `` ` ``, `\`). If not (`°`, an emoji, a zero-width space) it is
    `Identifier cannot contain U+XXXX` straight after a name or `$` name, and
    `Identifier cannot start with U+XXXX` anywhere else. At the start of a
    statement (`com\u{200B}.npc`) OpenSCAD reports it before the syntax error
    on the same line; we report both, the syntax error first.
  - An error the lexer finds in the token where a syntax error would be
    reported wins: `y = 2` then `"open` reports the unterminated string.
- **Recovery:** a run of tokens no statement can start is one `error` node
  and one diagnostic; parsing carries on after it.

## Scope (`SCADEditor/Language/`)

- **`ScopeResolution(tree, loader:)`** lists every **`Binding`** (a
  definition: name, **`Namespace`**, kind, and its name's file and range as
  identity) and every **`NameUse`** with its resolution: a binding,
  `.dynamic` (a `$` variable its callers set) or `.unresolved` (no
  definition found), across the document and the files it uses and
  includes. `references` every `use` and `include` as a **`FileReference`**; `trees`
  the document's tree and every file read.
  `assignmentGroups` groups every assignment to a name in a scope under the
  winning one; `uses(of:)` finds a binding's uses.
- **`ScopeResolver`** walks the tree in **`ScopeFrame`**s, two passes per
  statement list: declare (functions and modules are hoisted; a variable's
  binding is its last assignment), then resolve in order.
- **Rename** (**`RenamePlan`**): `make(renaming:to:in:source:)` takes a
  definition in the document and a new name, and gives every place its
  name is written (each assignment of a reassigned variable, from
  `assignmentGroups`; every use resolving to it, a parameter's named
  arguments included), or a **`RenameRefusal`** saying why not: not a name
  (the lexer must make it one identifier, not starting with a digit;
  OpenSCAD takes non-ASCII ones, as `é`), the same name, a `$` variable
  (callers set it), a name OpenSCAD has in that namespace, one another file
  defines, or a definition another file's use reaches. Then the rename is
  proven on a copy: the renamed text is parsed and resolved again, and
  every use in the document must mean what it meant (a definition here,
  where it moved to; a caller's `$` variable; or still nothing here), and
  the new name where each renamed definition is written must still mean
  that definition, not another of the name in the same scope. Switching
  the proof off failed the capture, shadowing, same-scope and unknown-name
  tests (`RenamePlanTests`).
- **Renaming apart** (`RenamePlan+Splitting`): `splitting(at:to:in:source:)`
  takes one of a reassigned variable's later assignments and splits its
  history there: the group's assignments before it, and every use of the
  name ending by the overwrite's statement's end (the group's before it,
  and any in its own value, which OpenSCAD reads as unknown at the top level
  or as an outer variable), take the new name. The plan carries a
  **`MeaningChange`** (the lines of the moved uses, and the line of the
  last renamed assignment, whose value they come to mean), and its proof is
  the rename's with those uses excepted: `firstUnexpectedMeaning` requires
  each to mean that assignment, where it moved to, and every other use to
  keep its meaning (`firstChangedMeaning` is the case with none excepted).
  Pointing the exception at the overwrite instead failed every split test.
  It refuses with `.notAnOverwrite` unless the assignment overwrites an
  earlier one; `freeName(splitting:in:)` suggests `x_1`, or the first
  number no definition has. `RenameApartTests` checks the text, the change,
  three assignments split at each overwrite, a module's, and that
  `x = 1; x = x + 1; assert(x == 2);`, failing as OpenSCAD fails it, passes
  once split (OpenSCAD echoes 2 for the split text too).
- **Extract** (**`ExtractPlan`**): **`ExtractSelection`** finds what a
  selection covers, its spaces and comments at the edges left out: a run
  of sibling statements (under the file, a block or a module call), or one
  whole expression; a cut token, statement or expression is neither.
  `make(selecting:named:in:source:)` refuses, as an **`ExtractRefusal`**, a
  selection defining a module or function, using `children()` or
  `$children`, or assigning a variable used or assigned again outside it,
  and a name that isn't one, is OpenSCAD's own module or function, or is
  defined already. The definition goes at the top level, at the start of
  the line of the top-level statement holding the selection; its
  **`Parameter`**s are the variables the moved uses mean that the top level
  can't see (by the top region's own bindings; `$` variables pass through
  the call), each under its own name so the moved text is unchanged, a
  module or function out of the top level's reach refused. A variable
  assigned literals only defaults to its value, worked out by the evaluator
  and written by `Value.literalText`, exactly (`6`, `0.3333333333333333`,
  never echo's six digits). A module's body is the statements, their later
  lines without the first line's indentation, a level in; a function's
  `= expression;`. The call passes each by name (`part(depth = depth)`).
  The two edits are applied from the end back, the call first where the
  definition is inserted at the selection's own start (a top-level
  selection). The proof (`ExtractPlan+Verify`) resolves the result: each
  moved use, matched in order, must mean its parameter, the moved
  definition it meant, or the same outside one (a `$` one may come from the
  caller); each use outside, what it meant where it moved; the call, the
  new definition, passing each parameter its variable. A missing
  definition or parameter is a refusal (`ExtractPlanTests` breaks a plan
  both ways), and the echoes of an extracted file match the original's. Statements become one
  call, so one child of the call holding them, which the name proof can't
  see: `ChildGrouping.refusal(wrapping:in:resolution:)` decides, as for
  Surround With…, and its refusal is `ExtractRefusal.grouping` (a
  `difference`'s later children extract together; its first with others,
  a maybe-child first, or several under `intersection`, `minkowski`, `intersection_for` or a
  module reading its children apart are refused, bare blocks read through).
  `ExtractCSGTests` has the
  pinned OpenSCAD export `RenameCase.scad`'s flattened CSG before and after
  extracting statements, a statement with parameters, an expression and
  the difference's holes, and requires the same tree once **`CSGShape`** takes out what a module
  call adds and doesn't change (`union()` read as `group()`; a `group()` of
  one child is that child; a group's children join a parent that unions
  them, and a `difference`'s when it is among its later children, since
  A − (B ∪ C) is A − B − C); a refused case, the first child extracted with
  the grips, gives a different tree. Flattening every group instead fails
  that test.
- **Inline** (**`InlinePlan`**): `make(at:in:source:)` takes the variable
  whose assignment, or one of whose uses, is at an offset, and gives each
  use the value's text and the assignment's removal (its whole line, return
  included, when nothing but spaces shares it), or an **`InlineRefusal`**: no
  variable there, a parameter or loop or `let` variable, a `$` variable, one
  assigned more than once (its lines listed), one used from another file,
  and a value holding `echo` or `assert`. A use's copy is parenthesized only
  when the value holds together less tightly than its place needs
  (`InlinePlan+Precedence`, from `Parser.binaryLevels`: `?:` and the
  `let`/`assert`/`echo`/function forms loosest, then each binary level,
  prefix, `^`, and calls, indexes, members and single values tightest; a
  binary's right operand needs one level more than its left, `^`'s base the
  tightest; arguments and brackets need nothing). The proof
  (`InlinePlan+Verify`) resolves and parses the result: each copy must be one
  node of the value's kind where it went, its names meaning what they meant
  at the assignment (a `let` inside it, its own copy's), and every other use
  what it meant (`InlineShadowed.scad`, whose value's `width` would mean a
  module's parameter, is refused). `InlinePlanTests` covers each rule, the
  echoes of an inlined file, and a copy without the parentheses it needs,
  refused. `InlineCSGTests` has the pinned OpenSCAD export the flattened
  CSG before and after inlining `InlineTarget.scad`'s variable and five of
  `RenameCase.scad`'s (one used in products, one a loop's local made of an
  expression), and requires the same `CSGShape`; a paste without its
  parentheses, written by hand, is another model. Both CSG suites export
  through `CSGShape.exported(from:)`.
- **Inline in the editor** (`SourceTextCoordinator+Inline`): Refactor ›
  Inline (⌥⌘I, `SourceNSTextView.inlineVariable(_:)`), or Inline in the
  context menu on a variable's name (`isVariable(at:)`), inlines the
  variable at the caret or the name clicked at once, only while the
  analysis is of the text shown, through the shared `replace`: one undo step
  called Inline, the first pasted value selected after, the selection back
  on undo. A refusal shows its message in the note popover jumps use
  (`showDefinitionNote`), at the caret. Every popover points through
  `NSTextView.revealedPopoverAnchor(for:)`, which scrolls the place into
  view and then takes `popoverAnchor(for:)`, in the view's own coordinates
  (for the caret, a sliver on its line): `firstRect(forCharacterRange:)` is
  on screen, and a popover given it pointed at the whole view, as the first
  inline notes did. A place out of view has no layout (TextKit 2 lays out
  only near the view), so without the scroll the anchor fell back to the top
  of the text, and the note showed outside the window; the fallback is now
  the top of what is in view. Each popover hosts its SwiftUI view through
  `NSPopover.host(_:)`, sized to it before showing: left to size itself
  after, it was placed for a larger first measure and kept its top edge as
  it shrank, so a note at a caret near the window's bottom showed about
  285 pt above it (`InlineEditorTests`, which checks where the note is
  drawn on screen).
- **Extract in the editor** (`SourceTextCoordinator+Extract`): Refactor ›
  Extract… (⌥⌘E, `SourceNSTextView.extractSelection(_:)`), or Extract… in
  the context menu while text is selected, opens **`ExtractView`** in a
  popover for the selection, only while the analysis is of the text shown.
  Its **`ExtractModel`** holds the name, suggested `part` or `value` by what
  the selection is (`_1`, `_2` when taken), and works the plan out as it is
  typed: the status names the definition it will make, or the refusal, and
  Extract is disabled while refused. Applied through the shared
  `replace(_:with:actionName:selecting:)` (`SourceTextCoordinator+Refactoring`,
  which rename uses too): both edits as one undo step called Extract, the
  call selected after, the selection back on undo (`ExtractEditorTests`).
- **Surround With… in the editor** (`SourceTextCoordinator+Surround`):
  Refactor › Surround With… (⌃⌥⌘S, `SourceNSTextView.surroundWith(_:)`),
  or Surround With… in the context menu (from the character clicked when
  nothing is selected), opens **`SurroundView`** in a popover at the
  target, only while the analysis is of the text shown. Its
  **`SurroundModel`** says what it wraps (the target's first line) or the
  refusal, and keeps the list as a `CompletionSession` filtered by the name
  typed (↑ ↓ choose; Return or a click accepts; the rows are
  `CompletionListView`'s). The plan is applied through
  `replace(_:with:actionName:selecting:)` as one undo step named Surround
  With, the indent the Tab setting's (`indentUnit`); then `placeCall`
  selects the call's first placeholder, or the caret stays after the `{`
  (`SurroundEditorTests`).
- **Child grouping** (**`ChildGrouping`**): whether wrapping a run of
  sibling statements in one call keeps the model. Children are read as
  OpenSCAD 2026.10.31 makes them (measured on its `.csg`): a bare block's
  statements are its parent's (`flattened`), and each statement's
  `Presence` is `certain` (a module call, `for`, `let`, a `#` over one;
  each makes a child, a `group()` even when empty), `never` (an
  assignment, a definition, `;`, `use`, `include`) or `maybe` (`if`,
  `echo`, `assert`, `%`, `*`, `!`, which may make nothing). `place(of:in:lazyUnion:)`
  finds the module call whose children the run is, through bare blocks;
  under anything else the run groups freely. `treatment(of:file:in:)` reads the
  call: built-ins by `separatingModules`, `difference` apart; a module of
  the document or a library by whether its body reads `$children` or calls
  `children` with an index; one whose body can't be seen as separating.
  `refusal(wrapping:in:resolution:)`: under a union, none; under
  `difference`, none after a certain child, else only a single certain
  child (`firstOfDifference`); under a separating call, only a single
  certain child (`separates(name)`). `ChildGroupingTests` covers each case;
  `SurroundCSGTests` wraps the knob's later children, its first child
  alone and two unioned statements in `union()` and requires the same
  `CSGShape`, and shows the refused first-with-grips wrap changes it.
  `intersection_for` separates: it intersects every statement of every
  pass, its body not unioned per pass (measured on 2026.10.31);
  `IntersectionForCSGTests` shows a wrap of two of its body's statements
  changes OpenSCAD's CSG and one alone doesn't, stock and under
  `lazy-union`, through **`WrapVerdict`** (the rule's verdict on a marked
  selection beside OpenSCAD's, with the features given).
  **Under `lazy-union`** (followed when the resolution's `features` hold
  it, `ChildGrouping+Place`): `place(of:in:lazyUnion:)` reads up through
  `for`, `if`/`else`, `let`, `echo`, `assert` and `#` as well as bare
  blocks, collecting the earlier siblings in each block on the way
  (`Place.before`; a statement before the run in a `for`'s body precedes
  it in every pass); `%` and `*` stop it (nothing they hold is in the
  model), `!` and the file make the holder `.topLevel`, whose children are
  each an object of their own, so only one certain child may be wrapped
  (`Refusal.topLevel`). A `for`, a `let` and an unindexed built-in
  `children()` (`isAllChildren`) are `maybe`, since each passes up any
  number. A module reads its children apart when such a `children()`,
  wrapped alone, would be refused where it sits; reading stops at
  `deepestModuleReading` (16) module bodies, a recursive module's
  included, and takes the module to separate. Measured on 2026.10.31's
  `.csg`: a user module's call still makes a `group()`, `intersection_for`
  is unchanged, and two overlapping top-level cubes export as two bodies
  (24 triangles) where their `union()` exports one (36).
  `ChildGroupingLazyUnionTests` runs each case with and without the
  feature; `LazyUnionCSGTests` has the pinned OpenSCAD, with the feature,
  export each wrap's CSG (`WrapVerdict`, `CSGShape.exported(from:features:)`, the top
  level kept apart) and requires the same model for every wrap allowed
  and a different one for every wrap refused.
- **Surround With…** (**`SurroundTarget`**, **`SurroundPlan`**,
  **`SurroundCandidates`**): `SurroundTarget.find` takes a selection of
  whole sibling statements (`ExtractSelection`), or for a caret the
  statement whose own text holds the first `(`, `[` or `{` at or after it
  in the tree's tokens (so never one in a string or comment): the innermost
  statement holding it, a block that is another statement's body counting
  as that statement's (an `else`'s as its `if`'s). An opener with no
  partner in `BracketPairs` (`unbalanced`), a statement not `isClosed`, one
  assigning or defining a name (which the call's block would hide), or a
  `ChildGrouping` refusal is a **`SurroundRefusal`**. `SurroundCandidates`
  offers the modules visible at the target whose own body (not a nested
  definition's) calls `children()`, then `BuiltinNames.modulesTakingChildren`
  but `echo`, `assert` and `intersection_for`, matched and sorted by
  `CompletionCandidates.matches`/`sorted`, a module of yours hiding a
  built-in of its name. `BuiltinChildrenTests` runs each built-in with a
  child through the pinned OpenSCAD and requires its `does not support
  child modules` warnings to name exactly the modules outside the table.
  `SurroundPlan.make` writes the call (`CompletionInsertion`, its
  placeholders) and `BraceWrap.layout`'s block (`SurroundPlanTests`).
- **Built-in signatures** (**`BuiltinSignatures`**, one
  **`BuiltinSignature`** per name in `BuiltinNames`): what completing a
  built-in inserts after its name, its leading arguments by position, each
  a **`Slot`**: a parameter, or a vector given to one whose components are
  the placeholders (`cube([x, y, z])`, `translate`, `rotate`, `scale`,
  `mirror`, `resize`, `square([x, y])`, `color([r, g, b, a])`); other
  modules take a few leading parameters (`cylinder(h, r1, r2)`,
  `polyhedron(points, faces)`, `text(text, size, font)`), those with none
  of note nothing. `BuiltinSignatureTests` writes one probe per line and
  runs OpenSCAD 2026.10.31 once (skipped, saying why, where it isn't
  installed): each module slot's name must be a parameter, filled at its
  position (`overrides positional argument` one argument later, not
  before), a vector slot must take a vector, and each function must take
  its slots' number. A built-in function's names are ours, OpenSCAD
  ignoring them. A last `echo` proves the whole file ran. Planting a wrong
  name, a swapped pair and a short count failed all three.
  `ScopeResolution.parameterNames(of:)` gives a user module's or
  function's parameters in order, from its own file's tree.
- **Built-in module parameters** (**`BuiltinModuleParameters`**): every
  parameter of each built-in module, `roof` included, in position order,
  every one of which can be given by position; `echo` and
  `intersection_for` are absent, OpenSCAD checking neither's arguments.
  Evaluation binds a built-in module's, `children()`'s and `assert`'s
  arguments to it (`assert` evaluating all of them, passing or not, as
  OpenSCAD does). `BuiltinModuleParameterTests` runs, for each module, each
  name at its position and one later, as many unnamed arguments as it has
  parameters and one more, an unknown name and a repeated one through
  OpenSCAD 2026.10.31 (with `roof` enabled) and through the editor, and
  requires the same argument warnings on every line; each completion slot
  must be the parameter at its position. **`OpenSCADProbeRun`**, shared
  with `BuiltinSignatureTests`, runs the probe lines and gives OpenSCAD's
  messages by line.
- **Built-in module values, checked by OpenSCAD**
  (`ModuleValueOracleTests`): **`ModuleValueProbe`** is the probe of
  `Spikes/BuiltinModuleValues.md`, every parameter of every module but
  `assert` and `children()` given each of 16 values alone, then lines
  written by hand for pairs of parameters, ranges of values and the facet
  variables. Each line carries the **`ModuleValueKind`**s it can give,
  taken from the parameters it sets, never from a message's words. The test
  runs every line through OpenSCAD 2026.10.31 and the editor, and requires
  the same messages, in order, on each line whose kinds have all landed
  (`ModuleValueKind.landed`), a line with none always. It also requires
  each kind to warn somewhere, so the probe reaches every check. Marking
  every kind landed failed 483 lines.
- **Visible names** (**`VisibleScopes`**, `ScopeResolution.visibility`):
  the resolver keeps every scope it makes in the document, with the text it
  governs (a body, a block, a call's children, a `let` or loop, a C-style
  `for`'s update section) and its definitions, and each assignment's value
  with its order rule. `names(at:)` gives every **`VisibleName`** at an
  offset, each with the definition a use written there would resolve to, by
  the rules below: inner scopes shadow outer in each namespace, a scope's
  own functions and modules beat used ones, a `let` or loop variable is
  seen after its own argument (a function literal in a `let` sees the
  whole `let`), an assignment's value sees only the variables assigned
  before it, and a `$` variable stops at a call's scope. A scope holds its
  text up to its end, the file's own its end too, so completion asks at a
  name's start. Used files' modules and functions are there; their
  variables aren't. `VisibleNamesTests` checks each rule, and, for every
  use in every fixture, that what is visible where it is written holds the
  definition it resolves to. `names(at:from:)` starts from a given scope
  instead of the innermost, and `variable(named:at:from:)` looks for one
  variable by the same rules (one shared check, `sees`) without listing the
  rest.
- **Shadows** (`ScopeResolution+Shadows`): `shadows()` gives each
  **`Shadow`**, a variable of an inner scope (parameter, assignment, `let`
  or loop variable; never a `$` one) with the name of one visible just
  outside it, by `variable(named:at:from:)` from the scope around it, and
  `readsOuter`: whether a use of the outer one lies between the inner name
  and its scope's end, which covers a `let`'s argument, an assignment's
  value (by the order rule) and a parameter's default (written before the
  body, and evaluated outside, as OpenSCAD echoes). `notedShadows()` drops
  those that read the outer, and `note(for:)` words the editor's note:
  `"width" hides the variable on line 4`, the hidden one's kind (parameter,
  loop variable, `let` variable) and, for another file, `on line 2 of
  "lib.scad"`. The rule is `Spikes/ShadowCount.md`'s, which counted them with
  `Tools/shadow-count.sh`. On `gears.scad` they take 7 ms in Release
  (`Tools/analysis-bench.sh`; 374 ms while each looked through every visible
  name). `ShadowTests` covers each kind; the Scope fixtures carry theirs as
  the `ShadowNotes` expectation, `ShadowFromOuter.scad` the excused kinds.
- **OpenSCAD 2026.10.31's rules**, checked by running it:
  - **Scopes**: a module body, a function, `let`, `for`, and the braces of
    `if`/`else` or of a module call's children each make one. **A bare
    `{ }` doesn't.** Nested modules and functions are visible only inside
    their parent, and hoisted there.
  - **Three namespaces**, variables, functions and modules, never clash. A
    call in an expression tries a function first, then a variable holding a
    function literal.
  - **The order rule**: a use in a statement sees its whole scope; a use in
    an assignment's right-hand side sees a same-scope variable only if that
    variable's first assignment comes earlier, else the enclosing scope's
    (`a = b; b = 2;` is unknown; `x = x + 1` reads the outer `x`). A function
    body or literal is evaluated when called, so it sees its whole scope.
  - **Parameters**: visible in the body, where an assignment can shadow one;
    a default is evaluated in the definition's scope and can't see the other
    parameters. `let` and `for` bind in order; a binding's own value reads the
    outer name (`let(i = i + 5)`).
  - **`$` variables** pass through calls: a `$` use is looked for up to the
    nearest module or function scope, or the children of a module call
    (which run inside the module), and past it is `.dynamic`.
  - A named argument's name is a use of the callee's parameter when the
    callee is defined in the file; a built-in's named arguments aren't uses.
  - `intersection_for` is a call to the parser, but its arguments are loop
    variables, as `for`'s are.
  - **A function literal in `let`** sees the whole `let`, itself and later
    bindings included, since it runs when called; the resolver defers its
    body until the `let`'s bindings are made (`deferredBodies`). Other
    values see only the bindings before them.
  - **A C-style `for`'s update** assigns in order, each assignment seeing
    those before it. One to a loop variable reassigns it; one to any other
    name makes a variable the later updates see. The condition and element
    don't see such a name, since on the first pass it doesn't exist; where
    an element does use one, our values differ from OpenSCAD's on later
    passes.
- **`ScopeResolution.warnings()`** gives OpenSCAD's messages about names
  and files, as **`Diagnostic`**s with a **`Severity`** (`.warning`,
  `.deprecated`), on its lines, the document's first:
  - each later assignment in a scope: `"x" was assigned on line A but was
    overwritten`, A being the first's line (across files, see below);
  - an unresolved use that isn't built in: `Ignoring unknown variable "u"`,
    `Ignoring unknown function 'f'` (a call that finds neither a function nor
    a variable), `Ignoring unknown module 'm'`. A name given directly to
    `is_undef` is silent; `$children` outside a module is unknown;
  - a name starting with a digit, on every line that defines or uses it
    (DEPRECATED).
  - `Can't open library 'x'.` for a `use`, and `Can't find include file
    'x'.` for an `include`, of a missing file;
  - OpenSCAD finds unknown names only in code it runs; the editor reports
    them in all code of the document's own file, and in no other: a
    library's code that never runs isn't the user's to fix (BOSL2 reads
    `BOSL2_NO_STD_WARNING` only where it never runs). A file that wasn't read (no loader, or it needs access) may
    define what it could supply: after an unread `include` no unknown name
    is reported, after an unread `use` no unknown function or module.
  - OpenSCAD warns of an unknown name each time the code naming it runs:
    once a pass of a loop, once a call of a module. `runtimeUnknowns()`
    gives each such use, the same set and messages, plus the document's
    `$` variables, and the evaluator (`warnIfUnknown`) warns each time it
    reads one that has no value: a non-`$` name always, a `$` one when no
    caller sets it and OpenSCAD has none (`$preview`, `specialDefaults`), so
    `$children` outside a module is unknown. An unknown function or module
    call warns without evaluating its arguments, as OpenSCAD does. The
    static warning and the evaluator's are the same diagnostic, so a loop
    shows one marker with its count, and code that never runs keeps the
    static one (`UnknownNameRepeatTests`, which runs the pinned OpenSCAD on
    a probe and requires each line's warnings and their counts).
  - **`BuiltinNames`** lists OpenSCAD 2026.10.31's built-in modules,
    functions, `$` variables and constants (only `PI`), the last two with
    their values for the evaluator, as `Tools/builtin-names.sh` found them by
    running it, each name in its own file.
- **Across files** (`ScopeResolver+Files`), as OpenSCAD 2026.10.31 does it,
  checked by running it:
  - **`include`** splices its file's statements into the statement list
    holding it, so its assignments merge with the scope's (last wins) and
    an `include` inside a module is local to it. A file already being
    included around an `include` is refused as missing, so a file including
    itself is included once more. OpenSCAD's include is textual, so it may
    also be a statement's child (`if (c) include <x>`), spliced there; the
    two differ only where the text wouldn't be a statement list.
  - **`use`** is a statement only at a file's own level (elsewhere a syntax
    error). It adds the file's functions and modules, not its variables, to
    the file's top scope (**`ScopeFrame.usedFunctions`**, `usedModules`),
    found after the file's own definitions; a later `use` wins. A used file
    is resolved once, in its own top scope, so it sees its own variables
    and its own includes come along; its uses don't (not transitive). A
    file used while being resolved (the document using itself) adds nothing.
  - **An overwrite across files** is reported only when the first
    assignment is in the document or in the overwrite's own file, and names
    the first's file unless both are in the document: `"x" was assigned on
    line 1 of "sub/c.scad" but was overwritten`. Another file is named by
    its path from the document's folder (`SourceFileID.path(from:)`), as
    OpenSCAD does (`../lib/f.scad`). A used file's own overwrites are
    reported.
  - Files come from a **`SourceLoader`**, which gives a **`LoadedSource`**:
    a **`LoadedFile`** (its tree and **`FileVersion`**: modification date
    and size), or why there is none. The app's **`FileSourceLoader`** finds
    them through `LibraryResolver` and keeps each tree in a **`ParseCache`**
    (by path, thread-safe through a `Mutex`) until its version changes, so
    an unchanged library costs a `stat`. A file found readable whose date or
    size can't be read (a cloud file not downloaded yet) is read anyway,
    uncached, never reported missing; the tests' **`MemoryLoader`** holds
    them in memory. Each **`LoadKey`** (a `<name>` from a file) is loaded
    once per resolution, and every load's **`LoadOutcome`** is recorded.
  - **A used file is resolved by a resolver of its own**
    (`ScopeResolver+UsedFiles`), so its result, a **`UsedFileResolution`**,
    doesn't depend on the file using it: its own functions and modules,
    everything it found, and every load it made, its used and included
    files' too. A **`UsedFileCache`** keeps them across analyses; one is
    reused while each of its loads gives the same file at the same version
    now, which also catches a different file being found. A result cut
    short by a `use` cycle depends on where it started and isn't cached.
    An included file resolves in the document's scope, so it is resolved
    again on every analysis; only its parse is cached.
- The fixture expectation **`Resolves`** (`SCADEditorTests/`) checks a use
  on a line resolves to the definition on another, `.dynamic` or
  `.unresolved`, and fails when either isn't there.

## Evaluation (`SCADEditor/Evaluation/`)

- **`Evaluation.run(_:preview:loader:cache:)`** evaluates a tree, as
  OpenSCAD 2026.10.31 does (each rule checked by running it), on its own
  thread with a 1 GiB stack, after resolving it with the files it uses and
  includes, and returns its **`Diagnostic`**s: the error that stopped it,
  since OpenSCAD stops at its first, and warnings, each naming its file. A file with a syntax error isn't
  evaluated. `preview` is `$preview`: true for a preview or `.csg` export,
  false for a render.
- **`Evaluator`** runs each scope as OpenSCAD does: its functions defined,
  then its assignments in the order of each name's first assignment, each to
  its last assignment's value (`ScopeResolution.assignmentGroups`), then its
  statements. Every name is found through `ScopeResolution`:
  a use's binding range keys its value in an **`EvaluationFrame`**, a
  reference type holding one running scope (lexical parent, and for a call
  its caller, which `$` lookups follow). **`FunctionValue`** is a function
  definition or literal with the frame it was defined in, **`ModuleValue`**
  a module's, each with its file.
- **Across files** (`Evaluator+Files`), following scope resolution: code
  runs in the file it was written in (`inSource` switches the current file,
  and marks an error leaving it as that file's). A statement list is
  expanded into **`ScopedStatement`**s, an `include` spliced from the file
  resolution recorded for it (`includeTargets`), refused as resolution
  refuses it. A call's arguments are evaluated in the caller's file, its
  parameters, defaults and body in the callee's. A function or module a
  `use` brings in is looked up in its used file's own top-level frame
  (`usedDefinitions`), made the first time with the file's definitions and
  assignments; none of a used file's statements run, so its `echo` doesn't.
- **Statements** run without geometry (`Evaluator+Statements`,
  `Evaluator+Modules`): `for`, `if`/`else`, `let`, `assert` and `echo` run
  their children; a block child is a new scope; a statement under `*` doesn't
  run. A user module (**`ModuleValue`**) binds its arguments as a function
  does, sets `$children` and `$parent_modules`, and runs its body; its frame
  holds the **`ModuleInvocation`**, so `children()` finds its call's
  children. Those run in a frame whose lexical parent is where they were
  written and whose caller is the module, so they see that scope's names
  and the module's `$` variables. `$children` counts what instantiates (not
  assignments, `;`, or `*` statements); `children(i)`, `([i, j])` and
  `([a : b])` pick by integer part, and anything else, or an index outside
  them, runs nothing. A built-in module evaluates its arguments and runs its
  children with the `$` variables it was passed; an unknown module does
  neither. `parent_module(n)` names the user module `n` calls out
  (`moduleStack`), 0 being the innermost; with no `n` it is 1, the module
  that called it (`parentModuleDefaultDepth`, checked against 2026.10.31). Module calls share `maximumCallDepth` with functions:
  "Recursion detected calling module 'm'" (OpenSCAD, by stack size, near
  15,000).
- **`Value`**: `undef`, bool, number (`Double`), string, vector,
  **`RangeValue`**, function and object. Truth: `undef`,
  `false`, 0, `""`, `[]` and an empty object are false, `nan` true. Indexing a range gives
  its parts, not its values: `[1:2:5][1]` is the step, 2 (BOSL2's
  `is_range` relies on it).
  - **`ObjectValue`**: named members in order (`object()` keeps the order
    written, a JSON import gives byte order; a repeated name keeps its first
    place and takes its last value), as 2026.10.31 has them (probed
    2026-12-10 through `import()` and `object()`, since only experimental
    builtins make one). **`ObjectValue.Builder`** builds one member by
    member: setting a name keeps its place, removing one forgets it, so set
    again it comes last. Printed `{ a = 1; b = "x"; }`, `{ }` when empty;
    `o.k` and `o["k"]` read a member, anything else (a missing name, a
    number index, a member of a non-object) `undef` silently; `for` steps
    through its names but `each` takes it whole; `len` counts its members;
    `==` compares names and values in order; other operators warn, two
    objects compared worded `operation undefined (object <= object)` as two
    `undef`s are (`ObjectValueTests`).
  - **Operators** (`Value+Operators`, `Value+Multiply`): anything on types
    an operator doesn't take is `undef`. `+`/`-` on vectors go element by
    element to the shorter; `*` between vectors is a dot product, vector by
    matrix, matrix by vector or matrix by matrix; bitwise operators take the
    numbers' integer parts as 64-bit integers. `==` needs the same type
    (`1 == true` is false); `<` orders numbers, strings by code point, bools
    and vectors (element by element), and is `undef` otherwise.
  - **Ranges** count `nextUp((end - begin) / step)` steps, as OpenSCAD does
    (`[0 : 0.1 : 0.3]` has 4 values); a zero step or infinite bound is too
    many values, which iterate as none. Values are `begin + i * step`.
  - **Indexing** takes the index's integer part (toward zero); `.x`, `.y`,
    `.z` are a vector's first three elements; strings index and iterate by
    Unicode scalar.
- **Calls** bind their arguments as OpenSCAD does (**`ArgumentBinding`**,
  from the names alone, so a pure value tested by `ArgumentBindingTests`):
  in the order written, an unnamed argument takes the next parameter not
  already named (`f(a = 1, 2)` sets `b`), and a named one its parameter, a
  repeated name's last value winning. A parameter no argument sets takes
  its default (evaluated where the function was defined), else `undef`; a
  `$` named argument that is no parameter is set for the callee. A built-in function
  wins over a variable of the same name. Calls nest up to
  `maximumCallDepth` (9,000; OpenSCAD stops by stack size, a simple
  recursive function between 9,000 and 10,000) before "Recursion detected
  calling function 'f'". A call to the function itself in tail position
  (through `?:`, `let`, `assert`, `echo` and parentheses) loops instead, up
  to OpenSCAD's 1,000,000 calls. A C-style `for` stops after OpenSCAD's
  1,000,000 iterations, "For loop counter exceeded limit".
- **Asserts** fail as `Assertion '<condition>' failed`, with `: <message>`
  when given one, on the `assert` keyword's line. **`ExpressionPrinter`**
  writes the condition back as OpenSCAD does: every binary and conditional
  parenthesised, grouping parentheses and unary `+` dropped, comprehensions
  in its own spacing (`[for(i = [0 : 3]) (i)]`).
- **Printing**: **`NumberFormat`** writes six significant digits, an exact
  half rounding up (on the double's exact value), trailing zeros dropped,
  exponent form below 1e-5 or from 1e6 (`1e-6`, `1.23457e+6`). `echo`
  quotes strings without escaping them; `str` writes them bare.
- **Literals**: **`NumberLiteral`** reads decimal and `0x` hex;
  **`StringLiteral`** reads `\n \t \r \\ \"`, `\xHH` (01–7F), `\uHHHH`,
  `\UHHHHHH`; an escape naming no character is a space, and any other
  escape drops its backslash.
- **`BuiltinFunctions`** has every pure built-in: the math functions,
  trigonometry in degrees exact where OpenSCAD's is (at 0, 30, 45, 60, 90
  and their reflections, and `asin`/`acos` of the values those give; radians
  as `x * (π / 180)`, matching it bit for bit), `len`, `concat`, `min`,
  `max`, `norm`, `cross`, `lookup` (interpolating between the nearest keys
  either side, in any order; the first entry must be a pair, a later one
  that isn't is skipped), `str`, `chr`, `ord`, **`Search`** (`search`,
  by what is sought: a number, a string's characters, or a vector's
  elements), the `is_` tests (exactly one argument), `version` and
  `version_num` (`undef` given any argument). `textmetrics`,
  `fontmetrics`, `dxf_dim`, `dxf_cross` and `rands` are `undef` with a
  warning that the editor doesn't evaluate them. Built-ins take every
  argument by position, in the order written, a named one's name ignored
  (`pow(exp=3, base=2)` is 9; `Evaluator.orderedArguments`), so a named one
  counts toward the number too; only `import()` and `object()` read names
  (`BuiltinNamedArgumentTests`).
- **Warnings** from evaluation use OpenSCAD's exact words (each probed) and
  land on the line where the expression, call or statement starts; every
  occurrence is reported, as OpenSCAD prints them.
  - **Operators** (`Value+OperatorWarnings`): `undefined operation (string +
    number)` for a pair of types an operator doesn't take, `operation
    undefined (undefined < undefined)` for two `undef`s compared;
    element-by-element work on vectors stays silent, as in OpenSCAD.
    `Value+Multiply` checks a vector product's sizes, then its contents, with
    OpenSCAD's messages (vector-by-matrix ones twice, as OpenSCAD prints them).
  - **Built-in functions** read their arguments through **`BuiltinCall`**:
    a wrong count is `f() number of parameters does not match: expected N,
    found M`, a wrong type `f() parameter could not be converted: argument
    i: expected T, found T (value)`, and the result `undef`. `norm`, `cross`,
    `search` and `parent_module` have their own messages.
  - **Ranges** warn as they are made when they step away from their end, and
    `Bad range parameter in for statement: too many elements (N)` when a
    `for` or `each` would step through too many.
  - **Calls** warn, from `ArgumentBinding` and in the order the arguments
    were written, about extra unnamed arguments (once a call), a name given
    twice, a named one that sets no parameter, and one that overrides a
    positional one, for user modules and functions, `import()`, and every
    built-in module but `echo` and `intersection_for`; calling a value that
    isn't a function is `Ignoring unknown function 'x'`. `children()` warns
    about an index outside the children or an argument of the wrong type.
  - `Undefined escape sequence` is found when the file is read, in all code
    (`SyntaxTree.escapeWarnings`, from **`StringLiteral.read`**).
  - A built-in module's warnings about its values come once its arguments
    are bound, from **`ModuleValueWarnings`**, a pure function of the module
    and its parameters' values giving OpenSCAD's messages in its order.
    The vector conversions are there: `cube`'s and `square`'s size,
    `translate`, `mirror`, `scale`, `rotate` and `import`'s `origin`, read
    by **`VectorConversion`** with OpenSCAD's leniency (two elements always
    convert, as zeros when either isn't a number; only `translate`, `rotate`'s angle
    and `origin` want finite numbers). `polygon`'s and `polyhedron`'s
    points are there too: points that aren't a vector stop the check, each
    point that won't convert is warned of (a polyhedron's read as
    `translate` reads its vector), then each path or face entry, an index
    converting as OpenSCAD's `size_t` cast does on Apple silicon and
    counted against every point given. The facet variables come first,
    for the modules that read them as they evaluate (`circle`, `sphere`,
    `cylinder`, the extrusions and `import`), looked up in the call's own
    frame so its `$` arguments and its callers' count: `$fn` warns when
    negative, `$fs` and `$fa` below 0.01, anything but a number reading as
    0. A radius beside its diameter (`circle`, `sphere`, `cylinder`'s
    three pairs), `cylinder`'s `r` or `d` beside an end's own, and
    `offset`'s `r` beside `delta` each warn only when both are numbers,
    `nan` and `inf` among them. `text`'s parameters, `sphere`'s `style`,
    `linear_extrude`'s and `rotate_extrude`'s are checked in each module's
    own reading order, not the order written (`text` reads `size` and `em`
    first): a type check passes `undef` and its own type, `sphere`'s
    unknown style is written unescaped, `linear_extrude`'s `height` wins
    over `h` unless `undef`, and each pair of names warns when neither is
    `undef`. `color` warns of a name or `#` code it can't parse
    (**`CSSColourNames`**, CSS's named colours in any case, or 3, 4, 6 or
    8 ASCII hex digits), then each of a vector's first four numbers out of
    range, then `alpha`, a number checked as a 32-bit float and written
    with one decimal, as OpenSCAD writes it.
- **Echoes** (`Evaluator.echo`): each `echo` statement or expression
  records an **`Echo`**, what OpenSCAD prints after `ECHO: ` (each value as
  it echoes, a named argument as `name = value`, joined by commas), its file
  and the line of its `echo` keyword. `Evaluation.echoes` keeps them in
  OpenSCAD's order, assignments' before statements', up to an error that
  stops evaluation; a file with a syntax error echoes nothing. An echo isn't
  a problem, so it isn't a `Diagnostic`. The echo fixtures and the
  `use`/`include` ones are checked against the `ECHO:` lines of OpenSCAD's
  own log (`EchoTests`).
- `BuiltinNames.specialDefaults` gives each `$` variable's value when
  nothing sets it (`$fn` 0, `$fa` 12, `$fs` 2, `$t` 0, `$vpr`, `$vpt`,
  `$vpd`, `$vpf`).

## Fixture tests (`SCADEditorTests/`)

- **`FixtureRun.run(_:expecting:)`** is the shared fixture-run method
  (`ENGINEERING_LOCAL.md`); `FixtureRunTests` runs every fixture through it.
  It is `async`, since evaluation runs on its own thread. Each run checks
  what the file carries: it reprints exactly; the parser's and the
  evaluator's errors are on exactly its `// expect: ERROR` lines, so a
  failing assert anywhere that runs fails it; and the warnings and deprecations about
  names, string escapes and evaluation are on exactly its `WARNING` and
  `DEPRECATED` lines (a `(no line)` marker comes from rendering and isn't
  compared). Its files are named by their paths and read with
  **`Fixture.loader`**, which finds a file beside the fixture only; only the
  fixture's own messages are compared. A later leaf adds geometry against
  `Golden/` (`preview-evaluate`).
  Each fixture's library files are read through `Fixture.loader`.
- **The library parse check** (`LibraryParseTests`) parses every `.scad`
  file of BOSL2, BOSL, NopSCADlib and MCAD and requires no syntax error.
  **`PinnedLibrary`** reads the pins in `Tools/libraries.txt` (name,
  repository, full commit). `Tools/fetch-libraries.sh`, run from a shell,
  fetches each at its pin into `Libraries/`, which git ignores: the tests run
  in the app's sandbox, which has no network, and the libraries' licences
  differ, so none is copied into the repo. The test reads them as it reads
  `Fixtures/`; when one isn't fetched or isn't at its pin (its detached
  `HEAD`), the test is disabled and says to run the script. A failure lists
  the first 10 errors by file and line.
- **The library benchmark** (`LibraryBenchmarkTests`) resolves a document
  including BOSL2's `std.scad` (33 files, 58,731 lines) through the fetched
  libraries, requires no warnings, evaluates a BOSL2 model
  (`cuboid(10, rounding = 1)`) requiring no messages, and prints how long resolving took
  with the caches cold and then warm, and finding the warnings. It is
  skipped, as the parse check is, when the libraries aren't fetched.
  Release, 2026-11-26: resolving 358 ms cold, 85 ms warm; warnings 22 ms.
  The same library `use`d: 338 ms cold, 54 ms warm.
- **`GoldenAnswers`** makes OpenSCAD's own answers in a test run
  (`Spikes/GoldenInTests.md`): it runs `golden.sh`, from
  `~Programming/3DBooleanRender/Tools`, with the real home folder, into a
  corpus of its own in the container (`tmp/Golden/<name>`) for the fixtures
  a test names. A corpus is reused while its last run finished (a stamp it
  writes last) and every fixture's copy still matches the repo's; tests
  asking for the same corpus at once share one run, since two runs into one
  corpus interleave their logs. Where OpenSCAD 2026.10.31 isn't in
  `/Applications` (its bundle version) or the script is missing, its tests
  are disabled with a message naming why. **`GoldenLog`** reads a fixture's
  `.log`: the `ECHO:` lines of its `== csg` run.
- **`Fixture`** loads one file below `Fixtures/` (`allPaths` lists all 118),
  parses it, and reads its markers as **`ExpectedMessage`**s, the same way
  `golden.sh` does. **`FixtureFeatures`** reads the experimental features a
  fixture is for, `// features: a, b`, as `golden.sh` does, which enables
  them for every run of it (a misspelled name draws OpenSCAD's
  unknown-feature warning, failing the run); the customizer export enables
  them too (`FixtureFeaturesTests`).
- **`FixtureExpectation`** is the hook for what a file can't say about
  itself: a protocol, so each kind of expectation is its own type, and each
  must record an issue when what it points at is missing.
- **`TreeShape`** prints a tree compactly for tests: `(+ 1 (* 2 3))`.

## Customizer (`SCADEditor/Customizer/`)

- **`CustomizerReader.parameters(in:)`** reads a file's customizer
  parameters as OpenSCAD 2026.10.31 does (`Spikes/CustomizerReading.md`):
  one walk over the root's children, tokens and statements, carrying the
  group, the caption and the parameter whose line comment may still come.
  A **`CustomizerParameter`** is its name, its literal `Value` (`number`,
  `boolean`, `string`, `vector` of numbers; `literal(_:in:)` reads only these),
  its `Control`, its group (`nil` after a block comment naming none), its
  caption, and the range its value is written in, for editing. Statements
  stop at the first `{` outside a comment, a string's included; a name
  assigned again replaces its entry in place; a file with a syntax error
  (`SyntaxTree.diagnostics`) has none.
- **`CustomizerAnnotation.control(for:comment:)`** gives the control: a
  checkbox for a boolean whatever its comment; for a number a slider
  (`Slider`: min, step, max, not a range type, since OpenSCAD's widening can
  leave min past max), a dropdown, or a spinbox; for a string a dropdown or a
  text field with an optional maximum length; for a vector fields, with a
  slider each when given a range. A slider is widened to hold its initial
  value at an end the comment wrote; a dropdown lacking the initial value gets
  it first, named as OpenSCAD writes it.
- **The panel** (**`CustomizerPanel`**, an `inspector` on the document
  window, its shown state in `editor.customizerShown.v1`; View › Show
  Inspector is SwiftUI's `InspectorCommands`, ⌃⌘I, beside a toolbar button)
  shows **`CustomizerGroup.grouped`**: a section per group where the file first
  names it, a parameter in no group in a header-less section. A
  **`CustomizerRow`** gives the caption (or name), the name beneath a caption,
  and the control: **`CustomizerSlider`** (the bounds sorted and the step made
  positive, since OpenSCAD's widening can reverse them; SwiftUI's stepped
  `Slider` then offers only min plus whole steps; a single value shows alone),
  **`CustomizerNumberField`** (field and stepper), **`CustomizerDropdown`**,
  a `Toggle`, **`CustomizerTextField`** (cut to its maximum length), and
  **`CustomizerVectorFields`**. Each takes an optional `change`; with none
  the control is disabled, so none offers a change the file won't take. The
  window passes one to every control (`customizer-edit`), below. It reads the parameters
  from each analysis's tree through `parameters(in:keeping:)`, which keeps
  the last reading while the tree has a syntax error (`CustomizerPanelTests`).
  The previews read `CustomizerPreviewData`'s text through the reader.
- **Writing a value** (`customizer-edit`): a control's change goes, with
  its **`CustomizerPhase`** (`whole`, `dragging`, `dragEnded`), through a
  **`CustomizerEditor`** the window shares with the coordinator
  (`SourceTextCoordinator+Customizer`). **`CustomizerEdit.replacements`**
  re-reads the text at that moment (the analysis may lag; a syntax error
  elsewhere doesn't stop it, `evenWithErrors`), finds the parameter by name,
  and replaces its value's text where the file assigns it last: in a vector
  only the numbers that changed, so its own spacing stays.
  **`CustomizerValueText`** writes a number in its shortest form, a stepped
  one rounded to its step's decimals first (`0.1` three times writes `0.3`),
  a string quoted with `"`, `\`, newline, tab and return escaped. The
  coordinator writes through `replace(_:with:actionName:selecting:)`, named
  "Set width", the selection kept on its text. A drag is written unrecorded
  as it moves (undo registration off), and at its end the start value goes
  back unrecorded and the final one is written recorded: one undo step, with
  no empty step behind it, since AppKit opens an event's undo group only
  when something registers (checked with a real run loop; the tests run it
  between events too). A slider reports a drag through `onEditingChanged`
  and a keyboard move as `whole`; a number field writes on commit, as typed;
  a text field keeps a draft and writes on Return or losing focus
  (`CustomizerEditTests`, `CustomizerEditorTests`).
- **`CustomizerReaderTests`** runs the pinned OpenSCAD's
  `--export-format=param` on each probe of the spike and on every fixture,
  and compares value by value (**`ExportedParameter`**, one shape for both
  readings; JSON booleans told from numbers by their Core Foundation type).

## Running OpenSCAD (`SCADEditor/OpenSCAD/`)

- **`OpenSCADInstall`**: the located `.app` bundle, its executable
  (`Contents/MacOS/OpenSCAD`), and whether it is quarantined (the
  `com.apple.quarantine` attribute on the bundle or the executable).
- **`BookmarkStore`** (`SCADEditor/Libraries/`): one granted location as a
  read-only security-scoped bookmark in `UserDefaults` under its key: the
  located bundle under `openscadBookmark.v1`, OpenSCAD's preferences file
  under `openscadPreferencesBookmark.v1`; a stale bookmark is rewritten, an
  unresolvable one logged and read as none.
- **`OpenSCADVersion`**: the `yyyy.mm.dd` in `--version` output, and whether it
  is the required 2026.10.31.
- **`OpenSCADArguments`**: the command lines, with absolute paths: `--version`,
  and a render to binary STL (`--export-format=binstl`) with
  `--backend=manifold` or `cgal` (**`RenderBackend`**). Binary, not ASCII:
  MeshViewKit read an 11,180-triangle export in 10 ms against ASCII's 430
  (its `ReadSpeedSpike`), and it keeps OpenSCAD's own numbers. `export`
  renders one set of a set file (`-p`, `-P`) in a given `--export-format`,
  for Export Variants… (a set name starting with `-` is taken as the
  value, checked on 2026.10.31).
- **`ProcessRunner`**: runs a child process, reading stdout and stderr together
  while it runs; past its timeout (120 s) or on cancellation it sends SIGTERM,
  then SIGKILL after 2 s, and reports no exit code. A launch failure throws
  (as does a working folder the sandbox won't enter). It can give the child
  standard input (written beside the read, then closed, so input larger
  than a pipe's buffer can't stall it), a working folder, and environment
  variables over the app's own. The child inherits the app's sandbox.
  Returns a **`ProcessResult`**.
- **`OpenSCADCheck`** turns an install into an **`OpenSCADStatus`**: not
  OpenSCAD (no executable), quarantined (neither run: macOS won't launch it,
  and only the user can clear it, from the Finder), and otherwise what
  `--version` says: ready for exactly 2026.10.31, the wrong version (named,
  or not known), or won't run (a launch that throws, a failed or stopped
  run). Each status's `message` names the version needed or how to fix it
  (`OpenSCADCheckTests`, with a stand-in runner and the installed one).
- **`OpenSCADLocator`**, one for the app, holds the chosen install from
  `BookmarkStore`, its scope open while the app runs, and its
  status; `choose()` runs an open panel at /Applications with OpenSCAD.app
  selected when it's there (a file URL as `directoryURL` selects it), saves
  the bookmark and checks it, and hands the bundle to
  `LibraryAccess.useOpenSCAD(_:)`.
- **`OpenSCADFeatureAccess`**, one for the app, reads which experimental
  features OpenSCAD's own Preferences › Features turn on, from
  `org.openscad.OpenSCAD.plist` in the real home folder's
  `Library/Preferences` (**`RealHome`**), once at launch and once when
  granted; never watched. `grant()` runs an open panel with that file
  selected, refuses any other file with an alert, and saves the bookmark;
  `forget()` removes it. Its **`OpenSCADFeatureStatus`** is not granted,
  unreadable (with the reason), or read; `enabled` is empty unless read.
  OpenSCAD rewrites the file by replacing it (a new inode), and the bookmark
  still resolves to the new file, across a relaunch, without going stale
  (`Spikes/FeaturesGrant.md`).
- **`OpenSCADFeatures`** reads the file's contents, binary or XML: each
  `feature.<name>` key holding a Boolean, the names on sorted; a key whose
  value isn't a Boolean (told by its Core Foundation type, so `1` isn't on)
  is left off and logged; names aren't checked against a list, as OpenSCAD
  warns of one it doesn't know. Data that isn't a property list, or isn't a
  dictionary, throws (`OpenSCADFeaturesTests`, `OpenSCADFeatureAccessTests`).
  Settings › Editor shows the status (**`OpenSCADFeaturesSection`**,
  **`OpenSCADFeaturesContent`**), a row per feature, with Grant Access… or
  Remove; a feature the editor's evaluation doesn't follow
  (**`EditorFeatureSupport`**: `followed` grows with each `feature-<name>`
  leaf) is marked "not yet checked by the editor", unless it is in
  `noEffect`, the features `Spikes/ExperimentalFeatures.md` found change
  nothing the editor shows (`isMarked`).
- **The editor's analysis follows features** through
  `ScopeResolution.features`, given to `ScopeResolution`,
  `DocumentAnalysis`, `EditorAnalysis.make`, `DocumentAnalyzer` and
  `Evaluation.run`; the evaluator reads it from the resolution, so the
  static warnings and evaluation agree. The app passes
  `OpenSCADFeatureStatus.followed`, the enabled features the editor follows
  (enabled ∩ `EditorFeatureSupport.followed`), so an enabled feature the
  editor doesn't follow evaluates as stock OpenSCAD. `SCADDocumentView`
  makes a new analyzer when that set changes. `FixtureRun` passes the
  fixture's `// features:`. **`ExperimentalBuiltins`** lists the built-in
  functions a feature gates (`import` → `import-function`; `object`,
  `has_key` → `object-function`, checked against 2026.10.31). A gated
  function whose feature is off is unknown, and its unknown-use messages are
  OpenSCAD's two, in its order: `Experimental builtin function '…' is not
  enabled`, then `Ignoring unknown function '…'`, statically and each time
  it runs (`runtimeUnknowns` maps a use to its messages;
  `ExperimentalBuiltinsTests`).
- **Gated built-ins in the editor**: while the resolution's `features`
  enable one, a gated built-in is colored as a built-in
  (`SyntaxHighlights`, through `ExperimentalBuiltins.isModule`/`isFunction`),
  offered in completion (`CompletionCandidates`, the analysis's features;
  none before the first analysis) and, for a gated module taking children
  (`ExperimentalBuiltins.modulesTakingChildren`: `roof`), in Surround
  With…'s list; disabled, it is none of these, as before. Its signature is
  in `BuiltinSignatures.gatedModules`/`gatedFunctions`, which
  `signature(of:in:)` reads beside the stock tables (`roof(method,
  convexity)`, `import(file)`, `has_key(object, key)`, `object()` by name).
  `BuiltinSignatureTests` runs the gated probes with every gated feature
  enabled, and `BuiltinChildrenTests` checks `roof` takes children
  (`GatedBuiltinsEditorTests`). Go to definition (`DefinitionLookup`) and
  the hides-a-built-in check of Rename and Extract (`RenamePlan`,
  `ExtractPlan+Make`) ask `ExperimentalBuiltins` with the same features,
  so every feature reads a gated name one way (`GatedBuiltinsLookupTests`).
- **`import()` as a function** (`Evaluator+Import`, followed under
  `import-function`) binds `file` and `type` as a function's parameters,
  with their warnings (`ArgumentBinding`). The format is `type` when that
  is a string (only `"json"`), else the extension in any case. A relative
  path is found beside the file holding the call, never on the library path.
  An unsaved document reads no relative file. The file is read through
  `SourceLoader.contents(of:)` (**`FileContents`**: its bytes, needs access,
  or missing; a folder reads as no bytes), so the folder grants apply, and
  a used file's call is checked against the features too. Each failure is
  `undef` and OpenSCAD's warning on the call's line: `Could not read file`,
  `Failed to parse file '…': <reason>`, `Unsupported file extension`,
  `Unsupported file type`, `No file extension or type`
  (`ImportFunctionTests`). **`JSONValueReader`** (with `+Strings`) reads the
  bytes as OpenSCAD's reader does: the first value only, a byte-order mark
  skipped, keys in byte order with a repeated key's last value, strict
  strings and numbers, overflow failing, `null` as `undef`. It keeps its own
  stack of open containers, so no depth exhausts a thread's stack, and
  fails past `maximumDepth` (256), since printing and comparing values
  recurse (`JSONValueReaderTests`). It reads into **`JSONNode`**s (object
  members in the file's order, repeats kept), which `value` turns into a
  `Value` with its own step stack, sorting keys and keeping a repeat's last.
  **`JSONReading`** says whose reading it follows: `importFunction` as
  above, or `parameterSetFile`, `-p`'s Boost reader, which takes the value
  alone (anything after it refused) and reads a number beyond a double.
- **`object()` and `has_key()`** (**`ObjectFunctions`**, followed under
  `object-function`) take every argument in the order written, named ones
  included (`Evaluator.orderedArguments`, which `ArgumentBinding` reads too). In `object()` a named argument sets its member; an
  unnamed one is an object, whose members are set, or a list of
  `[key, value]` entries to set and `[key]` entries to remove. It stops at
  the first argument or entry it can't take with OpenSCAD's message, spaced
  as OpenSCAD spaces it, and gives `undef`. `has_key(object, name)` is true
  for any member, `undef` ones included, and stops at its first bad argument
  (`BuiltinCall.object`). Checked against 2026.10.31
  (`ObjectFunctionTests`).
- **Members** (**`Evaluator+Swizzle`**, `Evaluator.member(_:_:swizzle:)`,
  followed under `vector-swizzle`): an object's member is read by key
  either way. Stock, only `x`, `y` and `z` name a vector's elements; under
  the feature `w` and `r g b a` do too, and one to four letters, all from
  one set (`xyzw` or `rgba`), pick elements, two or more making a vector
  and a letter past the end an `undef` element. Anything else is `undef`,
  silently (`VectorSwizzleTests`, `VectorSwizzle.scad`,
  `VectorSwizzleOff.scad`; checked against 2026.10.31).
- **`roof()`** (**`Evaluator+Roof`**, followed under `roof`) is the one
  gated module (`ExperimentalBuiltins.modules`, with `isModule` and
  `isDisabledModule` beside the functions'). Off, each call gives
  OpenSCAD's two messages, `Experimental builtin module 'roof' is not
  enabled` and then the unknown-module one, statically and each time it
  runs. On, it is a built-in module: its children run with the `$`
  variables it was passed, and a `method` other than `"voronoi"` or `"straight"` warns `Unknown roof
  method '<value>'. Using 'voronoi'.`, a string shown as its text and
  anything else as `echo` prints it; `undef` is silent. Its arguments are
  checked as every built-in module's are (`RoofTests`).
- **Renders with the features**: `RenderAction` passes the status's
  `enabled` to `RenderModel.start`, `RenderJob.run` and
  `OpenSCADArguments.render`, which adds `--enable=<name>` for each before
  `-o`. `OpenSCADFeatures.notEnabled(in:)` reads OpenSCAD's
  `Experimental builtin function|module '<name>' is not enabled` from the
  output into `RenderResult.notEnabled` (each name once, in order;
  `vector-swizzle` prints nothing, so can't be told). After a render that
  has any, with no grant and Not Now never chosen (`shouldAsk`,
  `openscadFeaturesDeclined.v1`), `RenderControls` shows
  **`OpenSCADFeaturesSheet`**: Grant Access… renders again once read, Not
  Now is remembered. Without a grant, that render's status line points to
  Settings (`RenderStatusLine.featuresNotRead`). `RenderFeaturesTests`
  checks the arguments, the message, a stand-in run and, through the pinned
  OpenSCAD, a file using `object()` with and without `object-function`.
- **Render** (**`RenderControls`**, a modifier on each document window): the
  toolbar's Render and Model › Render (F6, **`ModelCommands`**, through the
  focused scene's `renderAction`) check the chosen OpenSCAD; without a ready
  one they show **`OpenSCADSheet`** (the status's message, Download OpenSCAD
  2026.10.31 but for a quarantined copy, Try Again for one, and Choose
  OpenSCAD… or Choose Another…), and go on to render once one is chosen.
  With one, the window's **`RenderModel`** renders the editor's text as it
  is, unsaved: one render at a time, a new one stopping the last, the
  toolbar's button Stop while it runs, and **`RenderStatusLine`** under the
  editor saying how it ended. **`ModelPane`** shows the last mesh made
  beside the editor in MeshViewKit's `MeshViewV1`, kept and dimmed as out of
  date once a later render fails, is empty or is stopped (`RenderModelTests`).
  Its axes and grid follow **`ModelAxesPreferences`**: each shown and its
  `SRGBColor` (both on, `SRGBColor.white`, to start), saved as versioned JSON
  under `model.axes.v1` through `RawRepresentable` as `ThemeOverrides` is,
  unreadable text logged and replaced by the defaults, and handed to
  MeshViewKit as an `AxesStyleV1`. Settings › Editor's **`ModelAxesSection`**
  sets it, with Restore Defaults (`ModelAxesPreferencesTests`).
  It passes MeshViewKit's `allowsPinchZoom: true` and `allowsPan: true`: a
  trackpad pinch zooms, beside the buttons, and a two-finger drag slides the
  view, while scrolls over the editor still scroll it; checked by hand in
  the app as the standard asks.
  **`ModelSplit`** puts it beside or below the editor, as
  **`ModelViewPlacement`** says (saved by raw value under
  `model.placement.v1`, set by the toolbar's **`PlacementChooser`** and
  Settings' Model View section). One **`SplitLayout`** lays the editor, a
  **`SplitDivider`** and the model out along either axis, so changing axis
  keeps the editor's view, where `HSplitView` and `VSplitView` would rebuild
  it; each side keeps at least `minimumLength` while there is room
  (`ModelSplitTests`). Its third case, `window`, has no axis: the editor
  stands alone and the model shows in the shared Render window.
  **`RenderWindowModel`**, one for the app, holds the last render of any
  file as a `Shown` (file name and outcome; a stopped render makes none,
  so it changes nothing). **`RenderWindowFeed`**, on each document window,
  sends it every finished render, whatever the placement, watching
  `RenderModel.finishedCount` so a render ending exactly as the last did
  still counts; in Window mode it opens the window if it's closed, as
  choosing that placement does when there is a render to show, and hands
  the keyboard back to the window that had it (SwiftUI's `openWindow`
  always makes the opened window key). **`RenderWindowView`**, the
  `Window` scene's content, titles itself "Render — <file>", shows the mesh
  in `MeshViewV1` with **`RenderStatusLine`** under it, keeps the view (an
  empty mesh) through a failure so the next model keeps its angle and zoom,
  and closes itself when the placement leaves Window. Its size and place
  are kept by **`WindowFrameAutosave`**, AppKit's frame autosave on the
  hosting `NSWindow` (`render.window.v1`): SwiftUI keeps a frame only
  through state restoration, which macOS skips while "Close windows when
  quitting an application" is on, its default. Whether it is open is kept
  under `render.window.open.v1`; the first document window after launch
  reopens it when it was open at quit and the placement is still Window
  (`.presented` launch behaviour is suppressed by restored documents), and
  a close while the app quits (`willTerminateNotification`, observed
  synchronously) leaves it recorded as open (`RenderWindowModelTests`).
  Until a window's first model arrives, **`ModelViewWarmup`** holds an
  invisible 1×1 `MeshViewV1` of one triangle behind the editor, so
  RealityKit has started and built the model's and axes' materials before
  the first render needs them: that render's model reached the screen
  0.1 s after OpenSCAD rather than 0.5 (`render-timing`'s log events).
  Model › Render's focused value is **`RenderAction`**, a struct of what it
  acts on rather than a closure, so SwiftUI can compare it. Settings › Editor's **`OpenSCADSection`**
  shows the chosen app and its status, with Change…. The editor never waits
  on any of it.
- **`RenderJob`** gives OpenSCAD the editor's text, unsaved edits and all,
  on its standard input (`OpenSCADArguments.Input.standardInput`, `-`),
  with its working folder the document's own, so every relative path in
  it, a `use`, an `import`, one computed at run time (Kitchen's
  `import(kitDocument)`), resolves as from the saved file; nothing is
  rewritten. OpenSCAD searches for libraries along the editor's
  `LibrarySearchPath`, given as `OPENSCADPATH`: its own default user library
  is below the sandbox's `HOME`. A **`RenderJob.Launch`** holds what a run
  is given. If the sandbox won't let it start in the document's folder, it
  starts in the render's temporary folder (logged), where only absolute and
  library paths resolve, all the app could read from that folder anyway; an
  unsaved document starts there too. It renders with Manifold to a binary
  STL in that temporary folder, off the main actor
  (`@concurrent`, since approachable concurrency would otherwise keep a
  `nonisolated async` function on its caller's), cancelled with its
  task. **`RenderOutcome`** reads the answer as OpenSCAD 2026.10.31 gives it:
  `Can't open library` fails the render (OpenSCAD carries on without the
  file); an `ERROR:` line naming its place fails it, as does any `ERROR:`
  when OpenSCAD exits non-zero, with that line, OpenSCAD's `<stdin>` read
  as the document's name, unless OpenSCAD said earlier it couldn't read a
  file: that line is the reason, the error being what followed from it
  (Kitchen's assert on an unread `import()`). One with no place from a
  run that exited 0 is the geometry stage's (Manifold's `Input mesh is not
  closed!` as it repairs a mesh): OpenSCAD wrote the model, which renders,
  the error counted on the status line. An evaluation error stops at its
  statement yet exits 0 with the geometry before it, so it still fails; `Current top level object
  is empty` (exit code 1, and printed after any error too) is empty;
  otherwise the written STL is read into a `MeshV1` (MeshViewKit's
  reader; one it can't read fails the render), with its time. Beside the
  outcome, a **`RenderResult`** carries **`RenderMessages`**, parsed from
  the same output with `<stdin>` read as the document's name: each `ERROR:`,
  `WARNING:` or `DEPRECATED:` line ending ` in file <document>, line <n>` kept
  by line, one with no place kept apart, one about another file (a library)
  and `TRACE:` lines left out, repeats counted (`RenderMessagesTests`, on
  captured output; `RenderJobTests`, through the pinned OpenSCAD).
  It carries too the **`UnreadFile`**s: each file OpenSCAD said it
  couldn't read, in its four wordings (`import()` of JSON, of a mesh, of
  SVG or DXF, and `surface()`; only the JSON one names its file and line,
  `surface()`'s no line at all, so they are found by path, not placed on
  lines), once each, kept only when `FileStatus` says it exists but needs
  access, with the folder suggested: the lowest holding it and the
  document's (`UnreadFileTests`, on recorded output and through the
  pinned OpenSCAD with an unreadable JSON file). The status line offers
  **Grant access…** for the first (`FolderGrantPanel`), saying what it
  needs unless the render failed, whose reason names it already; a folder
  granted (`LibraryAccess.grantsVersion`) renders again while the last
  render had any.
  **`RenderModel`** keeps the last finished render's messages and the text
  it rendered. The status line adds the count of those with no place
  ("1 error, 2 warnings"), a link listing them in a `LineMarkerList`. The
  render's folder is removed once it returns. It logs
  `{"event": "render.finished", "v": 1, "outcome", "ms"}` (`RenderJobTests`,
  rendering through the pinned OpenSCAD: a file using a library beside it,
  importing a mesh beside it by a literal or a computed path, and using a
  library found only on the editor's search path renders, and the same text
  unsaved, or without that search path, doesn't; a document in a folder
  OpenSCAD can't start in renders from the temporary one).
- Logged under subsystem `com.npcdevelopment.scadeditor`, categories
  `process` and `openscad`.

## Batch script (`Tools/scad-batch`)

A zsh script, run as `scad-batch [--format F]… [--jobs N] [--openscad PATH]
model.scad sets.json folder`, or with `--list` and no folder to print the
file names only. It follows the batch naming rule (`ENGINEERING_LOCAL.md`);
the facts it rests on are `Spikes/BatchCLI.md`'s.

- **Only what ships with macOS:** zsh, `/usr/bin/jq` (jq-1.7.1-apple),
  `osascript` (JavaScript), `xargs`, `mktemp`. It sets `LC_ALL=en_US.UTF-8` itself, so
  non-ASCII names fold and measure the same under any caller's locale.
- **Set names** come from `jq --stream`, in the file's order with repeats
  kept (a set ends with the event closing its object, or, empty, with a
  single event): `keys_unsorted` would merge a repeat away. The file is
  first checked as OpenSCAD's `-p` reads it, since OpenSCAD renders a file
  it can't read as the defaults and exits 0: `osascript`'s `JSON.parse`
  (strict, nothing after the value, unlike `jq`, which takes `NaN`), then
  a search for an unpaired surrogate escape, which `JSON.parse` lets by.
  It must then hold a `parameterSets` object of objects (`jq -e`), and only
  one: a `jq -n --stream` count refuses a second, which OpenSCAD would
  ignore and `jq` read.
- **Names** replace `/`, `:` and `[:cntrl:]` with `-`, the byte length
  counted under `LC_ALL=C`. A name holding a NUL is refused first: `jq
  --raw-output0` can't print one and an argument can't carry it. Formats
  are checked next: two writing one extension (`stl` and `binstl`) are
  refused. Every candidate file's collision key comes from one `osascript`
  JavaScript call (`--` before the names, so a leading `-` isn't an
  option): NFD, lower, upper, lower, NFD, answering for each file the first
  with the same key; the checks then run in `BatchNaming`'s order.
  `iconv -t UTF-8-MAC` was dropped: it truncates characters beyond the
  Basic Multilingual Plane (🧩 became U+F9E9) and leaves combining marks
  unordered, and towlower misses full folding (`ß`/`ss`).
- **Formats:** `stl` (binary), `asciistl`, `binstl`, `3mf`, `off`, `obj`,
  `wrl`, `pov`, `svg`, `dxf`, `pdf`, `png`, `csg`. `--export-format` applies
  to every `-o` of a run, so binary STL and another format can't share one;
  each set and format is a run of its own, always with `--export-format`.
- **Experimental features** are read, unless `--list`, from
  `~/Library/Preferences/org.openscad.OpenSCAD.plist` or `--preferences`'
  file, and passed to every run as `--enable=<name>`, printed first as
  `features: a, b` (or `none`). `plutil -convert xml1` reads it binary or
  XML; JSON can't be used, as OpenSCAD's file holds data values. The XML is
  required to hold a top-level dictionary (plutil takes plain text as an
  old-style string), and `awk` takes each top-level `feature.<name>` key's
  next line: `<true/>` enables it, `<false/>` doesn't, anything else is
  warned of and left off, as the app reads them. No file is said on
  standard error and renders with none; an unknown name is only warned of
  by OpenSCAD.
- **Refused before anything runs** (exit 2): a bad command line, an
  unreadable model or set file, a naming refusal, and, unless `--list`, an
  OpenSCAD whose `--version` isn't `OpenSCAD version 2026.10.31` or a
  preferences file that isn't a property list of settings.
- **Rendering:** the (format, name) pairs go NUL-separated to
  `xargs -0 -n 2 -P jobs`, which runs the script again as
  `--render-one format name` (paths through `SCAD_BATCH_*` variables). Jobs
  default to half the active processors, OpenSCAD's renderer being
  multithreaded itself. Each run writes into a hidden `.scad-batch.XXXXXX`
  folder inside the output folder and is moved into place only when
  OpenSCAD exits 0 with a non-empty file, so a failed or interrupted render
  leaves no partial file; the folder is removed on exit. A run that fails
  prints `FAILED  <file>` and OpenSCAD's `ERROR` lines (else its last three)
  and the batch carries on, exiting 1 at the end. An existing file of the
  same name is replaced.
- **Tests** run the script from the repo through `ProcessRunner`
  (`BatchScript`): `BatchScriptNamingTests` checks names and every refusal
  in `--list` mode, with no OpenSCAD; `BatchScriptRenderTests` renders
  `CustomizerDropdown.scad` through the pinned OpenSCAD (binary STL of the
  set's size, a 3MF, nothing else left in the folder), a failing set beside
  a good one, and refuses another OpenSCAD; `BatchScriptFeatureTests`
  renders a `.zy` swizzle assert with `vector-swizzle` on (beside data
  values and other keys) and off, with no preferences file, with a
  non-Boolean value, and refuses a file that isn't settings.

## Batch naming and set files (`SCADEditor/Batch/`)

The batch naming rule and the reading of a set file in Swift, which
`Tools/scad-batch` follows check for check, in the same order, with the
same messages.

- **`BatchFormat`**: the script's `--format` names one for one
  (`fileExtension`; `exportFormat`, where `stl` is `binstl`).
- **`BatchNaming.files(for:formats:) throws(BatchNamingRefusal)`** gives
  each set's `BatchFile`s (set name, format, file name), each set's formats
  in turn; or the first refusal: a NUL in any name, no sets, no formats,
  two formats sharing an extension, then name by name a repeat, an empty
  name, a hidden file, a name over 255 bytes, a collision.
  `BatchNamingRefusal.message` is the script's text after `scad-batch: `.
- **Names are compared by their bytes**, never as Swift strings, whose `==`
  and hashing treat canonically equivalent strings as one: `Café` composed
  and decomposed are two sets (no repeat) but one file (a collision).
- **`stem(of:)`** replaces `/`, `:` and what `BatchNameText.isControl`
  says, which calls `iswcntrl` in the `en_US.UTF-8` locale (through
  `uselocale`, as Swift doesn't see `iswcntrl_l`), the call zsh's
  `[:cntrl:]` makes: macOS counts U+200B as a control, Unicode doesn't.
- **`collisionKey(of:)`** is NFD, lowercased, uppercased, lowercased, NFD:
  full case folding (`ẞ` uppercases to itself, hence lowercase first).
  `BatchNamingTests.theKeyMatchesTheVolume` writes each pair of a list
  into the test's container and requires the key to agree with whether
  the volume took them for one file (`ß`/`ss`, `ǅ`/`ǆ`, U+F900/U+8C48 one;
  `İ`/`i`, fullwidth `Ａ`/`A`, `²`/`2`, 🧩/U+F9E9 apart).
- **`BatchNamingParityTests`** runs the script's `--list` and the Swift
  rule on 45 cases (separators, C0/DEL/C1 and format characters, case and
  composition, the volume's pairs, repeats, empty, leading dots, 255 bytes
  either side, NUL, no sets, every format) and requires the same names, by
  byte, or the same message.
- **`ParameterSetFile(data:) throws(ParameterSetFileError)`** reads a set
  file through `JSONValueReader` in `parameterSetFile` mode, keeping its
  bytes (`data`, so a batch passes OpenSCAD the file it listed) and its
  `setNames` in the file's order, repeats kept, as the script lists them.
  It refuses JSON OpenSCAD can't read (`notJSON`, with the reader's
  reason), JSON without a `parameterSets` object of objects (`notSetFile`),
  and `parameterSets` twice (`repeatedParameterSets`), with the script's
  messages. `besideModel(_:)` is the file the customizer keeps: `box.json`
  for `box.scad`.
- **`ParameterSetReading.read(_:for:)`** reads one from disk: `read`,
  `missing`, `needsAccess` (an `UnreadFile` naming the folder the model and
  the file share, through `LibraryResolver.commonFolder`, or the file's own
  for an unsaved model), `failed` with the system's reason, or `refused`.
  Its status and contents are injected for `ParameterSetFileTests`.
- **`ParameterSetFileParityTests`** writes 13 files (a saved one, a
  byte-order mark, `1e999`, a surrogate pair; `NaN`, `Infinity`, trailing
  data, a second document, a trailing comma, a comment, a raw tab, an
  unpaired surrogate, invalid UTF-8) and runs each through the app, the
  script's `--list` and the pinned OpenSCAD, which must echo the model's
  value (else the test fails, never passes), and says `Cannot open
  Parameter Set` in its echo file when it can't read one. What OpenSCAD
  reads, the app and the script read; what it can't, both refuse as not
  JSON.

## Export Variants (`SCADEditor/Batch/`)

Model › Export Variants… renders a batch from the app, by the same rule
and with the same OpenSCAD command as `Tools/scad-batch`.

- **`BatchExportChoices`**: the set file, the chosen sets by index (a
  repeated name is a row of its own), and the formats
  (`offeredFormats`: binary STL, ASCII STL, 3MF, OFF, OBJ, WRL; STL alone
  by default). `files()` passes the chosen names, in the file's order, to
  `BatchNaming`, with every row of a chosen name, so a repeat is refused
  even when one of its rows is chosen. It adds two refusals the script
  can't meet (`BatchNamingRefusal.noSetChosen`, `noFormats`).
- **`BatchExportJob.run`** renders one `BatchFile` as Render does, through
  `RenderJob`'s launch (the editor's text on standard input, the
  document's folder as working folder with its fallback, the library
  search path, the enabled features), with `OpenSCADArguments.export`:
  `-p` a copy of the set file's bytes, `-P` the set, `--export-format`.
  OpenSCAD writes into a fresh folder of its own, and the file moves into
  the output folder (replacing one of its name) only once the run
  succeeded and wrote something. A run is read through
  `RenderJob.problem`, which Render's `outcome` also uses, plus two
  failures of the batch's own: an empty model, and OpenSCAD's `Cannot
  open Parameter Set`, which it otherwise follows by rendering the
  defaults.
- **`BatchExportRun`** runs a batch's files in a task group, at most
  `defaultJobs` (half the active processors, as the script) at once, a new
  one starting as one finishes; each file's **`BatchFileState`** is
  waiting, rendering or finished with its **`BatchFileOutcome`** (written,
  failed with OpenSCAD's words, stopped). Stop cancels the group, which
  stops OpenSCAD (`ProcessRunner`), and marks the files waiting stopped.
  It logs `batch.finished` with its counts.
- **`BatchExportModel`**, one a window, reads the set file through
  `ParameterSetReading`: the one beside the saved model, or one opened
  (kept while the window's model is the same file). Reading again keeps
  the formats chosen, and the sets while the file names the same sets
  by their bytes.
- **`BatchExportControls`** puts the sheet on the document window and
  `exportVariantsAction` in the focus for `ModelCommands`. Export checks
  OpenSCAD (`OpenSCADLocator`), saying in the sheet what's wrong when it
  isn't ready, then asks before replacing files in the folder (by
  `fileExists`, so case-insensitively, as the volume). A granted folder
  reads the set file again.
- **The sheet**: `BatchExportSheet` holds `BatchSetFileStatus` (why no
  sets show, with Open Set File… and Grant Access…), `BatchSetList`,
  `BatchFormatChoices`, `BatchFolderRow`, the refusal, then
  `BatchProgressList` of `BatchProgressRow`s and `BatchExportSummary`.
  `BatchExportPanels` opens a JSON file and chooses or makes a folder,
  each good until the app quits.
- **Tests**: `BatchExportChoicesTests`; `BatchExportRunTests` with a
  stand-in OpenSCAD (the cap, a replaced file, Stop, each failure's
  reason, one that won't start); `BatchExportRenderTests` through the
  pinned OpenSCAD (two sets, one named `-big/er`, in STL and 3MF from
  standard input; an assert failing one set while the other is written; an
  unreadable set file failing); `BatchExportModelTests`.

## Export STL (`SCADEditor/Export/`)

Model › Export STL saves the model, then renders it to a file the user
chose once for it, replacing that file on each export after
(`ENGINEERING_LOCAL.md`, `Spikes/ExportBookmark.md`).

- **`ExportModelAction`** (`exportModelAction` in the focus, put there by
  **`ModelExportControls`**) checks OpenSCAD, showing Render's sheet when
  it isn't ready; saves through **`DocumentSaver`**; then takes the
  remembered destination or asks in **`ExportPanel`**, a sheet suggesting
  `box.stl` beside the model. Cancelling either panel ends it.
- **`DocumentSaver`** finds the `NSDocument` behind the SwiftUI window
  (`NSDocumentController.document(for:)`, the window from
  **`WindowReader`**/**`WindowReference`**) and calls
  `save(withDelegate:didSave:contextInfo:)`, which saves at once or shows
  the save panel for a new document, awaiting its `didSave` through
  **`SaveCallback`**, which keeps itself alive through `contextInfo`.
  SwiftUI documents no save a view can wait on; that `DocumentGroup`
  windows are backed by `NSDocument` was checked in the debugger. With no
  document found, it logs and exports nothing.
- **`ExportedFile`** is a read-write security-scoped bookmark and the
  standardized path it was chosen at; `destination()` returns the file
  only while the bookmark resolves to that path, so a file moved (the
  Trash included) or deleted asks again. **`ExportedFileStore`** keeps one
  per model, keyed by the model's path, as JSON under `exportedFiles.v1`;
  storage it can't read asks again.
- **`ModelExportJob.run`** renders the saved text as Render does
  (`RenderJob`'s launch, `OpenSCADArguments.render`, binary STL, the
  features enabled) into a fresh folder in the container, read through
  `BatchExportJob.failure`; a run that writes nothing, or an empty file,
  fails whatever its exit code, as OpenSCAD exits 0 when it couldn't write.
- **`ModelExportModel`**, one a window, runs one export at a time: the
  job, then **`ExportedFilePlacement`** (`replaceItemAt` over a file
  there, else a move) inside the bookmark's scope, then the bookmark made
  again, as the replace left it stale. A failure or Stop leaves the old
  file whole. It logs `export.finished`. **`ModelExportOutcome`** and
  **`ModelExportStatusLine`** show running with Stop, then how it ended,
  until dismissed.
- **Tests**: `ExportedFileTests` (in place, replaced, moved, deleted,
  resolving elsewhere, per model across launches, unreadable storage);
  `ModelExportJobTests` with a stand-in OpenSCAD (the arguments, exit 0
  writing nothing, an empty file, OpenSCAD's error naming the model, an
  empty model, no folder left, placing and replacing);
  `ModelExportModelTests` (written and remembered, replaced and still
  found, a failure leaving the old file, Stop, dismiss). Saving and the
  panels were checked by hand.

## Libraries (`SCADEditor/Libraries/`)

- **`LibraryResolver.resolve(_:from:)`** finds the file a `use` or `include`
  names as OpenSCAD 2026.10.31 does (checked by running it): the folder of
  the file holding the statement (none for an unsaved document) (so a nested file's own `use` resolves from
  its own folder), then **`LibrarySearchPath`**: `OPENSCADPATH`'s folders,
  the user library `~/Documents/OpenSCAD/libraries` (in the real home, from
  **`RealHome`**: in the sandbox `HOME` is the container), then the located
  OpenSCAD's `Contents/Resources/libraries`. The user library's place before
  OpenSCAD's own is the manual's; the two hold identical MCAD here, so it is
  unverified. An absolute path is looked for only where it says.
- The first folder holding the file wins, readable or not, since that is the
  file OpenSCAD outside the sandbox reads. A **`LibraryLookup`** is
  `.found(url)`, `.needsAccess(url, suggesting:)` or `.missing`. The folder
  suggested is the one grant that covers it: for a file found from the
  document's folder, the lowest folder holding both the document and the file
  (`../lib/Pieces.scad` from `Stove/parts/Door.scad` suggests `Stove/`); for a
  library file, its library folder.
- **`FileStatus.of(_:)`** opens the file: the sandbox lets `stat` see a file
  it may not read and fails its `open` with `EPERM`, so `.needsAccess` and
  `.missing` (`ENOENT`) are told apart. OpenSCAD's own libraries, inside its
  app bundle, are readable without a grant.
- **`GrantedFolderStore`** keeps the granted folders as read-only
  security-scoped bookmarks under `grantedFolders.v1`: added (a folder inside
  one already granted adds nothing), listed (a stale bookmark is written
  again, one that no longer resolves is dropped and logged) and removed.
  **`SecurityScopedBookmark`** makes and reads the bookmarks for it and for
  `BookmarkStore`.

## Editor analysis (`SCADEditor/Editor/`)

- **How long it takes**: `Tools/analysis-bench.sh [file]` builds
  `Tools/AnalysisBench` with `-O` from the app's language, evaluation,
  library and analysis sources (into the ignored `build/`) and prints each
  stage's best of 5; with no file it times BOSL2's `gears.scad` (11,245
  lines, 731 KB). 2026-11-27, Release: lexing 4.2 ms, parsing (with
  lexing) 28 ms, scope resolution 23 ms, scope warnings 8 ms, escape
  warnings 1.7 ms, highlights 2.7 ms, bracket pairs 2.8 ms, folds 1.8 ms;
  the whole analysis 60 ms (150 before `analysis-speed`); evaluation 10 ms.
  What's left is spread through the parser and scope resolution. A
  `SyntaxNode` makes its `nodes` when asked and `tokens` in one pass;
  `walk` and `forEachToken` visit without making arrays. Keeping `nodes` in
  each node was tried and made parsing slower (28 to 38 ms) than it saved.

- **`DocumentAnalysis`** is everything the editor reads from one version of a
  document, from one parse: the `SyntaxTree`, `ScopeResolution`,
  **`SyntaxHighlights`**, **`BracketPairs`** and fold regions. A `Sendable`
  value, so it can be worked out off the main actor.
- **`LiveTokens`** is a text's tokens kept current through edits without
  lexing it all again. For a new text, **`TextEdit`** finds the changed span
  in UTF-8 (the bytes both texts share at the start and the end; several
  edits read as one span). The same `Lexer` resumes at the token holding the
  byte `lookBehind` (3) bytes before the span, since a token can be decided
  by up to two bytes past its end (`1e` then `+3`), knowing the last
  significant token, and stops at the first token boundary past the span
  where an old token starts with the same last significant token before it:
  the lexer's whole state, so everything after lexes as before and is kept,
  moved. A `/*` opened runs to the next `*/`. Tests require equality with a
  full lex, on hand-picked edits and seeded random ones (GameplayKit) across
  every fixture. Release, `gears.scad`: 0.8 ms a keystroke.
  The tokens also carry each identifier's name style (`names`, parallel to
  `tokens`) and the analysis's `pairs`: `named(by:)` stamps them from an
  analysis of the very same text; an edit keeps the names of the tokens it
  keeps (the few lexed again are plain until the next analysis), and drops
  the pairs, whose offsets it made stale. `style(at:)` is a token's style:
  its kind's (`HighlightStyle(lexical:)`, shared with `SyntaxHighlights`)
  or its name's.
  **`LiveTokenizer`** keeps one window's live tokens current off the main
  actor: text first, one update at a time toward the latest; then the
  latest analysis names them (`analysed(_:)`), the comparison of the two
  texts off the main actor too; it publishes once nothing newer waits. The
  window keeps one beside its `DocumentAnalyzer`, whose loop it shares the
  shape of; they're left apart until a third needs it.
- **`SyntaxHighlights`** gives each token its **`HighlightStyle`** from the
  tree and scope resolution, never from a pattern of its own: comment, string
  (an import path included), number, keyword, `$` variable, a module or
  function the file defines (where it is defined and where it is used), a
  built-in, or an error token. Plain names and punctuation get no span.
  `spans(overlapping:)` finds a stretch's spans by binary search.
- **Syntax coloring** (`SourceTextCoordinator+Coloring`): the live tokens'
  styles as display attributes in the text storage, whole lines at a time,
  and the caret's bracket pair's background from their `pairs`. The lines
  colored are **`ColoringReach`**'s: those in view and as many again above
  and below (`screensAhead`), since a line colored while in view is laid out
  again and TextKit lays the viewport out from its old anchor, AppKit
  scrolling back to hold it, so scrolling up stalled near the top; a line
  is colored before it comes into view instead. A
  line is colored once per `ColoringKey` (the tokens' update, the edit
  count, the style): scrolling colors only the lines newly in reach, since
  changing a paragraph's attributes makes TextKit lay it out again; new
  tokens or a new style color them afresh. `ScrollAfterUndoTests` scrolls a
  600-line file up 300 pt at a time and requires every step before the top
  to move at least half that (colored only in view, the last steps moved
  12 to 236 pt). A taller window shows its new rows as it grows
  (`SourceTextCoordinator+LiveResize`): the text view's height is its
  text's, so only the clip view's frame changes, and TextKit 2 left the
  uncovered rows empty until a live resize ended, a plain TextKit 2 view as
  much as ours (the editor spike, `EditorSpikeCoordinator+LiveResize`, which
  showed laying the viewport out on each frame change fills them). The clip
  view's frame change lays the viewport out and marks the view for display;
  `LiveResizeTests` makes a window taller and requires the viewport to reach
  the new bottom row before the run loop turns (without it, laid out to
  offset 240 with the bottom row at 550). A wider window already redrew as
  it grew. The pair's highlight is taken
  away and set on its own as the caret moves. It runs when new tokens are
  shown, when the style changes, when the caret moves, and after each layout
  of the viewport (`SourceNSTextView` overrides
  `textViewportLayoutControllerDidLayout`, the moment what is in view is
  known: the first layout, scrolling, resizing), just after that layout
  pass, never inside it. Tokens are checked against the text once per
  update, against the document's own string (which they were made from, so
  usually a pointer check), then by an edit count. Typed text starts plain
  (`textView(_:shouldChangeTypingAttributes:toAttributes:)`). Main-thread
  cost (Debug, `gears.scad`): tokens shown 1.0 ms, the view colored again
  0.4 ms.
- **`SyntaxTheme`**, a value the coordinator holds: each
  **`ColorSlot`**'s color (the nine styles' text and the bracket pair's
  background), the standard one named in the asset catalog
  (`Syntax/…`, light and dark values, Xcode's default themes where they have
  the style) unless the user chose another, and, where color alone can't carry it, a cue the text system
  draws rather than sets: an error token's dotted underline (nothing else is
  underlined), so it can't be taken for the equally red string by a reader
  who can't tell red from green. Comments and strings carry their own marks
  (`//`, quotes); keywords are known words. Every style keeps the editor's
  one font: bold keywords and italic comments were tried and dropped, as a
  face can change a line's height (a proportional family's bold is taller),
  which needed a shared line height to keep the grid. `SyntaxThemeTests` require every standard color, and plain text
  over the bracket pair's background, to reach 4.5:1 (WCAG AA) against the
  editor's background in light and dark.
- **Chosen colors** (**`ThemeOverrides`**): an sRGB color
  (**`SRGBColor`**, each component checked to 0…1) per slot per
  **`ThemeAppearance`** (light, dark), kept under
  `editor.theme.overrides.v1` as versioned JSON
  (`{"schemaVersion": 1, "colors": [{slot, appearance, color}]}`, in slot
  order with sorted keys so the same choices save the same text) through
  `RawRepresentable`, so `@AppStorage` reads it live; it defines its own
  `==`, by the colors, as the standard library's for a `RawRepresentable`
  type compares `rawValue`, which made equal choices unequal; text it can't read (another version, an
  unknown slot, a component out of range) is logged and the standard theme
  is used. `SyntaxTheme(overrides:)` makes each overridden slot's color once,
  a dynamic `NSColor` giving each appearance its own (the standard one,
  resolved, where only the other is chosen); its equality is the
  overrides', and it is part of the `ColoringKey`, so a choice recolors the
  view without an edit or an undo step. Settings (**`ThemeColorsSection`**)
  shows a Light and a Dark well per slot (**`ThemeColorWell`**, opacity
  off), each with a warning and its ratio below `SyntaxTheme.minimumContrast`
  (4.5:1, `SRGBColor.contrast(with:)`, WCAG's formula) against the
  background or, for the bracket pair, under plain text; the color is used
  regardless. Restore Defaults clears every choice. Settings
  (**`EditorSettingsView`**) is in tabs: Editor
  (**`EditorPreferencesSection`**), Colors (**`ThemeColorsPane`**),
  Folders and Shortcuts. The Shortcuts tab (**`ShortcutsTab`**, showing
  **`ShortcutsPane`**) keeps nothing: **`ShortcutCatalog`** lists the
  commands by group (Find, Completion, Folding, Navigate, Refactor, from the
  commands' own titles) and reads each one's key from the app's menus,
  written by **`KeyEquivalentText`** (⌃⌥⇧⌘, then the key), when the tab
  shows and each time the app becomes active, so a key changed in App
  Shortcuts shows; a command the menus don't hold is shown as missing and
  logged. Then the keys the editor reads itself (F5, Tab, ⌘-click), marked
  fixed. **Open System Settings** opens the app (**`SystemSettingsApp`**),
  not a page in it: macOS documents no such link, so the tab writes out the
  path (`ShortcutCatalogTests`). The Colors tab pins two **`ThemeSampleView`**s above the wells,
  Light and Dark, each a short read-only model in `SourceTextView`
  (`isEditable: false`, still selectable, so a click shows the bracket
  pair; `fixedAppearance` sets the scroll view's appearance) with every
  style, so a change to either well shows whatever the Mac's appearance.
  There is no theme picker until a second theme exists
  (`teaching-presentation`).
- **`BracketPairs`** pairs an opening and closing bracket only when they are
  direct tokens of the same node, so a bracket in a string or comment, or one
  the parser gave no partner, pairs with nothing. `pair(atCaret:in:)` takes the
  bracket after the caret, else the one before. While typing, before the
  analysis lands (an edit drops its pairs), `BracketPairs(counting:)` pairs
  the live tokens' brackets with a stack instead: strings and comments are
  tokens of their own, and a closer matching no waiting opener pairs with
  nothing. The coordinator counts once per token update (`countedPairs`).
- **Auto-closing** (**`AutoClosing`**, pure logic, and
  `SourceTextCoordinator+AutoClosing`, through
  `textView(_:shouldChangeTextIn:replacementString:)`): typing `(`, `[`,
  `{` or `"` inserts its closer after the caret when the next character is
  a space, the end of the line, a closer, `;` or `,`, and never in a string
  or comment (`LiveTokens.isInStringOrComment(at:)`, from the live tokens
  while they are of the text shown, else the lexer run on the text now);
  with a selection it wraps it, keeping it selected. The pairs it inserted
  (`AutoClosing.Pair`) move with edits and are forgotten when the caret
  leaves them; typing a closer just before an inserted one steps past it,
  and Delete between one removes both. Inserted pairs, like folds, move
  with the exact edit from `textStorage(_:willProcessEditing:…)`: by
  `didProcessEditing` the storage has widened the edited range to the end
  of the paragraph as it fixes attributes (typing at 6 reports `{6, 8}`).
  Each change goes through
  `insertText(_:replacementRange:)`, so it reaches the document and undoes
  as one step (`AutoClosingTests`, `AutoClosingEditorTests`).
- **Wrapping on `{`** (**`BraceWrap`**, pure logic, asked first by the
  same delegate method): `{` typed with no selection exactly at the start of
  a statement wraps the outermost closed statement starting there (a
  modifier, chain, block or `if … else` whole). The replacement runs from
  the caret to the statement's end, or past comments after it on its line:
  `{`, a line break, the caret line's indentation plus one level (the Tab
  setting's spaces, or a tab), the statement with one level before each
  later line (not a blank one, nor one starting inside a string), a line
  break, the indentation and `}`. Code after it on its line stays after the
  `}`; the caret lands after the `{`. The tree is the analysis's while it is
  of the text shown, else the file parsed then. One `insertText(_:replacementRange:)`,
  so the `{` and the wrap are one undo step; no pair is recorded, as the
  closer isn't after the caret. Anywhere else `AutoClosing` decides
  (`BraceWrapTests`, `BraceWrapEditorTests`). The layout,
  `layout(from:to:opening:in:indent:)`, is Surround With…'s too.
- **The gutter** (**`EditorGutter`**, an `NSRulerView` subclass), the
  scroll view's vertical ruler with the text view as its client, made by
  `SourceTextView.makeEditor`, so the text view stays TextKit 2
  (`Spikes/FoldGutter.md`). It is always shown, so the text never shifts
  when a first control appears. It has two columns: the line numbers'
  (`numbersWidth`, 0 when they're off), then the controls', as wide as a
  control a line high plus padding (`EditorGutter.controlWidth(for:)`);
  `size(for:numbersWidth:)` sets its thickness, only when it changes, as the
  style, the setting or the last line number does. A click in the
  controls' column goes to `clickRow`; a press in the numbers' column, and
  a drag from it (the text autoscrolling past the edges), goes to
  `selectRows` with the row pressed, the row under the pointer, and, with
  shift, the selection the press began with. `rowsInView()` turns the viewport's layout fragments
  into **`GutterRow`**s (a line's start, its band in the gutter, its first
  row's height and baseline, a wrapped line being one row); the empty line
  after a final newline, which TextKit lays out as the last paragraph's
  last line fragment, is a row of its own. Drawing hands each row in the
  dirty band to `drawRow`, which what the gutter holds sets. The
  coordinator redraws it after each viewport layout. AppKit may draw a
  ruler more than once a display (`EditorGutterTests`).
- **Line numbers** (`SourceTextCoordinator+LineNumbers`): each row a line
  starts on is numbered, right-aligned in the numbers' column, on the row's
  baseline, in **`LineNumbers`**' font (the editor's at 85%, digits one
  width); the caret's line in the primary label color, the rest secondary.
  **`LineStarts`** indexes the text shown in UTF-16, lines ending at `\n`
  as `SourceText` counts them, so a row after a lone `\r` has no number;
  it is built again at most once per edit, when first asked (4.6 ms for
  `gears.scad`'s 11,245 lines, Debug). The column is as wide as the last
  line number's digits, so it widens only at 10, 100, 1,000 lines; folded
  lines aren't rows, so the numbers skip them. Shown unless Settings turns
  them off (`editor.lineNumbers.shown.v1`). Clicking numbers selects whole
  lines (`SourceTextCoordinator+LineSelection`): a row's range is its line,
  newline included (`LineStarts.end(ofLineHolding:)`), through any folded
  text after it (`FoldState.endOfHidden(holding:)`), so a folded block's row
  selects the block; that selection opens no fold (`isSelectingLines`)
  (`LineStartsTests`, `LineNumbersTests`, `LineNumberEditorTests`).
- **Completion context** (**`CompletionContext.at(_:in:)`**, from the live
  tokens): the **`CompletionPlace`** at the caret, `statement`,
  `expression`, `dollar` or `none`, and the name typed up to the caret,
  with its start in UTF-8 (to ask `VisibleScopes`) and its range in UTF-16
  (to replace). Nothing completes in a comment, string or `use <…>` path,
  on a number, after `.`, or for a name after `module` or `function`; a
  name starting with `$` is `dollar`. Inside an unclosed `(` or `[` it is an
  expression; elsewhere the token before decides: `;`, `{`, `}`, `else`, a
  `#` (or a `!`, `*` or `%` where a statement starts) begin a statement,
  and after `)` what the brackets follow decides (a module header, or a
  call, `if`, `for` or `let` where a statement starts, is followed by one;
  `let(…)` in an expression isn't). Finding the open bracket scans back:
  3.1 ms at the end of `gears.scad`'s 123,100 tokens, Debug
  (`CompletionContextTests`).
- **The completion list** (`SourceTextCoordinator+Completion`):
  **`CompletionCandidates`** offers, for a context, the names visible at
  the name's start in the namespaces its place allows (a statement:
  modules and variables; an expression: variables and functions; `$`:
  `$` variables) and the built-ins for them, matched by the start of the
  name ignoring case, yours first, then built-ins, each alphabetical; a
  name of yours hides the built-in of its name. The analysis may be older
  than the text: its names are used only while the text before the name is
  unchanged since it was analysed, else only built-ins until the next.
  Each **`CompletionItem`** carries its kind and origin (`line 12`,
  `lib.scad:3`). **`CompletionSession`** is the open list: its items, the
  chosen one (kept while narrowing still offers it), the name's start. Two
  characters typed and a 0.3 s pause open it (`CompletionRequest`), or
  Edit › Complete (⌥Esc, **`CompletionCommands`**, a menu item so App
  Shortcuts can rebind it) and F5 at once (the text view's `complete:`,
  overridden); it opens
  only once the live tokens are of the text shown, and narrows as each new
  set arrives. **`CompletionPanel`**, a borderless, non-activating child
  panel below the name, hosts **`CompletionListView`** and
  **`CompletionRow`**, so the keyboard stays in the text view: the
  coordinator's `textView(_:doCommandBy:)` takes ↑, ↓, Return, Tab and Esc
  while it is open. Moving the caret off the name closes it. Accepting
  replaces the name typed through the text view (`shouldChangeText`, the
  storage, `didChangeText`), after `breakUndoCoalescing`, so it undoes
  alone (`CompletionCandidatesTests`, `CompletionEditorTests`, which group
  each simulated action for undo as a key event is grouped).
- **The symbol menu** (`SourceTextCoordinator+Symbols`):
  **`DocumentSymbols`** lists a tree's own definitions as
  **`DocumentSymbol`**s in file order: top-level modules, functions and
  variables, and the modules and functions inside a module one level
  deeper; bare `{ }` blocks are opened up, and nothing from `use` or
  `include` is listed. `innermost(at:in:)` gives the one a place is in.
  Each analysis is shown once (`show(_:generation:)`, by the analyzer's
  generation); its symbols go to the window's **`EditorNavigator`**
  (observable, set after SwiftUI's update, never during it) with the one
  the caret is in, which **`SymbolMenuButton`**, a toolbar menu, shows.
  Choosing one, there or in the `NSMenu` ⌃6 opens under the caret's line
  (`definitionsMenuPoint()`, through `revealedPopoverAnchor(for:)` as the
  popovers are, so a caret out of view is scrolled to first)
  (**`NavigateCommands`**, through `SourceNSTextView.showDefinitions(_:)`),
  selects its name, opening a fold holding it, while the text before it is
  still the text analysed (`DocumentAnalysis.isCurrent(upTo:in:)`, which
  completion shares) (`DocumentSymbolsTests`, `SymbolNavigationTests`).
- **Rename in the editor** (`SourceTextCoordinator+Rename`): Refactor ›
  Rename Symbol… (⌃⌘R, **`RefactorCommands`**, whose titles are each the
  only one of their kind in the app's menus so App Shortcuts can rebind
  them by title, through
  `SourceNSTextView.renameSymbol(_:)`), or Rename Symbol… at the top of the text
  view's context menu (the delegate's `textView(_:menu:for:at:)`, an
  editable view only, carrying the location right-clicked), opens **`RenameView`** in a popover at the caret, only while the analysis is of the text shown. Its
  **`RenameModel`** completes the definition's name from
  **`RenameCandidate`**s (the document's definitions in order, a
  reassigned variable once, `$` variables left out; SwiftUI's
  `textInputSuggestions`), chooses the one at the caret first (the
  definition written there, or the one a use there means), asks which when
  two share the name, and shows the `RenamePlan`'s count of places or its
  refusal, as Markdown. Applying replaces every place through the text view
  (`shouldChangeText(inRanges:replacementStrings:)`, the storage,
  `didChangeText`) after `breakUndoCoalescing`, as one step named Rename;
  the selection is registered with the undo manager before the text, so
  undo puts it back after restoring the text; the selection follows the
  renamed name. A rename not opened or applied says why in the log
  (**`RenameLog`**) (`RenameModelTests`, `RenameEditorTests`).
- **Renaming apart in the editor** (`showRenameApart(at:)`): OpenSCAD's
  overwrite warning, among `documentMarkers(renameApart:)` (each warning at
  a later assignment of a group), carries **Rename…**, which reaches the
  coordinator through `EditorNavigator.renameApart`. It selects the
  overwrite's name and opens the same popover with the definition fixed
  (`RenameModel.isFixed`: only the new name, started as `freeName`), its
  status the plan's `MeaningChange`, and its button **Rename and Change
  Meaning**; applied as any rename, one undo step that restores the
  selection (`RenameApartEditorTests`).
- **Jump to definition** (`SourceTextCoordinator+Jump`):
  **`DefinitionLookup`** finds the use of a name at a place in the document
  and where scope resolution resolved it, a **`DefinitionTarget`**: a name
  in the document (`here`), another file's (`elsewhere`, by its path from
  the document and line), a built-in, a `$` variable callers set, or
  nothing; each but `here` has a `note`. ⌘-click (the text view's
  `mouseDown`, only when a name is there, so ⌘-drag elsewhere still
  selects), or ⌃⌘J at the caret, selects `here`'s name, opening a fold
  that hides it, while the text before it is the text analysed; the rest
  show the note in a transient popover (**`DefinitionNoteView`**), closed
  when the caret moves. Each jump pushes where it left from onto
  **`JumpHistory`** (50 places, moved with each exact edit, view state);
  Go Back (⌃⌘←) pops it. While ⌘ is held (`flagsChanged`, and
  `mouseMoved` through a tracking area of the text view's own), the name
  under the pointer is underlined by **`LinkUnderlineView`**, beneath the
  text as the placeholder tokens are, and the pointer becomes a hand
  (`DefinitionLookupTests`, `JumpEditorTests`).
- **Placeholders** (`SourceTextCoordinator+Placeholders`): accepting a
  module or function inserts **`CompletionInsertion`**: its name and, unless
  a `(` already follows, its call, its leading arguments as placeholders
  (`BuiltinSignatures` for a built-in, a vector slot's components each one;
  every parameter of yours, by `ScopeResolution.parameterNames(of:)`).
  **`Placeholders`**, view state like auto-closing's, holds the unfilled
  ones and the call's range, moved by each exact edit
  (`willProcessEditing`); an edit touching one fills it. The first is
  selected; the coordinator's `textView(_:doCommandBy:)` takes Tab and
  Shift-Tab between them once the list is closed; a caret leaving the call
  ends them. Typing over one replaces it, auto-closing standing aside. They
  are drawn by **`PlaceholderTokensView`**, the text view's lowest subview,
  above its background and beneath TextKit's text views, as rounded tokens
  from the layout's segments (`NSTextView.segmentRects(for:)`, which the
  find client's match rectangles share), never as attributes
  (`CompletionInsertionTests`, `PlaceholderEditorTests`; the editor
  harness, `CompletionHarness`, is shared).
- **Folding** (`SourceTextCoordinator+Folding`): **`FoldSpans`** finds,
  from the live tokens while they are of the text shown (cached per token
  update), every bracket pair (the analysis's or the counted) and block
  comment with a line between its opening and closing lines, one
  **`FoldSpan`** per opening line, the one hiding most: the opening line's
  start, the hidden lines, the closing line's end, the hidden line count.
  Statements spanning lines fold too (`fold-statements`):
  **`MultilineStatements`** finds them in the analysis's tree (every
  statement kind but blocks, `use`, `include` and `;`), and the live tokens
  carry them (`LiveTokens.statements`), moved by edits that miss them and
  dropped by one that touches them, until the next analysis. A statement
  fold hides every line after its first, its last included unless code
  follows it there; `gears.scad` then has 1,144 spans (687 from brackets
  alone), Fold All 15 ms, a scroll step 5 ms.
  A closing line holding only its closer (and `;` or `,`) is hidden too,
  and its text goes in the badge (`let( ⋯ 5 lines )`); one shared with
  other code (`} else {`) stays shown. Lines come from `SourceText`'s own
  line index (`lineIndex(of:)`, `utf16Start(ofLine:)`), not by bridging the
  text to `NSString`: 11 ms for `gears.scad`'s 687 spans, where `lineRange`
  on the bridged string took 117 ms on every token update. **`FoldState`**
  holds the folds by where they start, with their line counts and closers,
  and a merged, sorted index of what they hide, so `hides(lineStartingAt:)`
  is a binary search (1 µs, against 21 µs scanning 687 folds); moved by edits
  before them and opened by an edit that touches one (the opening line's
  newline included) or a selection reaching into one. The coordinator is
  the content manager's delegate and skips the paragraphs of hidden lines
  (`Spikes/FoldGutter.md`), then lays out again; the text, the storage and
  undo never change. Folding moves a caret out of the hidden lines first.
  Laying out again moves everything, as TextKit 2 re-estimates what isn't
  laid out, so `foldsChanged(keeping:)` keeps an anchor line (the one
  folded or unfolded, else the top line in view) where it was on screen,
  scrolling until it holds, four passes at most: folding a function in the
  middle of `gears.scad` moved its line 52 pt before, 0.2 pt after.
  The gutter draws a fold's triangle (SF Symbols `chevron.right` folded,
  always; `chevron.down` open, while the pointer is over it) and a click
  toggles it. **`FoldCommand`**s (View › Fold, Unfold, Fold All, Unfold
  All) reach the focused editor through `SourceNSTextView.performFoldCommand(_:)`,
  sent by **`MenuAction`**, which the Find commands share; when nothing
  focused takes a fold command (the find bar's field has focus, outside the
  text view's responder chain), it goes to the key window's editor. A fold's badge
  is a **`LineMarker`** of kind `.folded` (ranked below an echo, neutral),
  added to the messages in `setMarkers`, with an Unfold action; settling
  reads only the messages (`LineMarkers.messages`). Markers on hidden lines
  aren't placed: with folds closed the offsets in view reach across many
  hidden lines, and laying out a row for each took 424 ms a scroll step on
  `gears.scad` with everything folded. Fold All there takes 12 ms and a
  scroll step 3.5 ms (`FoldingSpeedTests`, which prints them). Tested by
  `FoldLogicTests` and `FoldingEditorTests`.
- **`FoldRegions`** turns each pair with at least one line between its
  brackets into a **`FoldRegion`**: the lines between them, one region per
  opening line (the outermost).

## Documents and the editor (`SCADEditor/Document/`, `SCADEditor/Editor/`)

- **`SCADDocument`** is the app's `Document` (macOS 27's protocol, opened
  by `DocumentGroup`, the app's first scene): an `@Observable` class holding
  the text, read and written whole through `FileWrapperDocumentReader` and
  `FileWrapperDocumentWriter`. `revision` counts the times the text was
  replaced from outside the editor (opened, reverted); typing doesn't
  change it, so the editor replaces its text only then. An untouched
  File › Duplicate saves with no work of ours: under SwiftUI's
  `PlatformDocumentController` the copy is an `NSDocument` that is edited
  and a draft, with an autosave file, and allows Save, Save As…, Move To…
  and Rename… (measured on macOS 27.2, 2026-11-29; it once couldn't be
  saved until edited).
- **`SourceFileText`** turns a file's bytes into text and back exactly:
  UTF-8 with Swift's validating decode (Foundation's drops a byte-order
  mark), line endings untouched. A file that isn't UTF-8 is refused with
  `fileReadInapplicableStringEncoding`, and logged.
- **The type** is `org.openscad.scad` (**`UTType.openSCADSource`**), declared
  in `Info.plist` as an imported type conforming to plain text and source
  code: no app declares one, OpenSCAD included, so the system knew `.scad`
  only as a dynamic type. The document type's handler rank is `Alternate`, so
  OpenSCAD stays the default app for `.scad` files. The sandbox grants
  user-selected files read-write.
- **`SourceTextView`** shows the text in a TextKit 2 `NSTextView` (plain
  text, no automatic substitutions), made with its scroll view by
  `SourceTextView.makeEditor(isEditable:)`, which the tests use too. It is
  searched with AppKit's find bar, but a finder of our own rather than the
  text view's, whose private client skips folded lines
  (`Spikes/FindInFolds.md`): `SourceNSTextView.finder`, an `NSTextFinder`
  with incremental searching, shown above the text, whose client
  **`EditorFindClient`** hands it the whole text and selects through the
  text view (`usesFindBar` is off; the text view passes the find actions it
  receives to its finder and asks it to validate them). Searching as you
  type, the finder shows a match (typed, or by Find Next) by scrolling the
  client to it without selecting it, so the client's
  `scrollRangeToVisible` opens the folds holding the match
  (`SourceNSTextView.revealFolds`) before it scrolls; a single selection
  opens them too, and several selected at once (Find All) open none. The finder hears of every
  change first, from `shouldChangeText` (and of a text replaced from
  outside, from `willProcessEditing`). Searching as you type reads the
  text in the background, so the client keeps a copy behind a lock, the
  document's own value set at every change, and never reads the text view
  off the main actor; it reports a match's rectangles from the layout's
  text segments, in the text view. Its client holds the text view
  weakly; the text view owns both, for its life, as AppKit's delayed find
  indicator needs. ⌘F, ⌘G, ⌘E and Find and Replace come with it, and a
  replace runs through the text view, so it reaches the document and a
  Replace All undoes as one step (`FindInFoldsTests`, which type into the
  bar and yield while the background search reports) (`FindBarTests`, which put back the
  system's find pasteboard after each test). Every suite that drives a find
  bar is nested in **`FindPasteboardSuites`**, serialized, since the find
  pasteboard is one for the whole process: side by side, one suite's search
  string replaced another's and Find Next found nothing. SwiftUI's default Edit menu has no Find, so
  **`FindCommands`** adds only a Find submenu of **`FindCommand`**s (Find,
  Find and Replace, Find Next and Previous, Use Selection for Find, with
  the Mac's keys), not `TextEditingCommands`, whose Substitutions could
  make the editor insert characters the user didn't type. Each sends
  `performTextFinderAction:` to the focused text view, found first:
  `sendAction` to a target that can't take it raises, so with no taker it
  logs and does nothing. **`SourceTextCoordinator`** connects
  them. It hands the text view the window's undo manager (SwiftUI's, the
  document's) through `undoManager(for:)`, so typing undoes and redoes
  through it, a typed run as one step as the text view coalesces typing, and
  SwiftUI sees the change and autosaves. It follows the text storage
  (`didProcessEditing`), not the text-did-change notification, which undo
  and redo don't send.
- **Analysis in the editor**: **`DocumentAnalyzer`**, one per window,
  analyses the document after each edit (`onChange` of its text or file
  URL, from `\.documentConfiguration`). One analysis runs at a time, off
  the main actor (`@concurrent`); edits made meanwhile collapse into one
  more, of the latest text, and a result for text that has since changed is
  dropped, never shown. Each result shown is logged as
  `{"event":"analysis.done","v":1,"durationMS":…,"diagnostics":…,"files":…}`
  (category `analysis`). **`EditorAnalysis`** is one result:
  `DocumentAnalysis` (now with every parser, scope and escape message,
  resolved through the libraries) and evaluation's messages, evaluation
  reusing the analysis's resolution (`Evaluation.run(_:resolution:)`).
- **Asking for access**: `EditorAnalysis.accessNeeds` lists each file
  needing a grant on the document's own `use` or `include` that leads to it,
  directly or through the files it reads at any depth (the resolution's
  references, followed from each `.loaded` file once, so a cycle ends), once
  per line and file (**`AccessNeed`**: where the document's `<…>` is, the
  file, the folder suggested, and `neededBy`, the file naming it when that
  isn't the document). Then each JSON file `import()` couldn't read for
  want of a grant (`Evaluation.unreadImports`, **`UnreadImport`**, recorded
  when `FileContents` says it needs access): on its call when the document
  makes it, else on the document's `use` or `include` whose files reach the
  file holding the call; its folder the lowest holding both the document and
  the file, or the file's own for an unsaved document (`ImportAccessNeedTests`). The window adds a warning marker for each, "Can't
  read `<name>` without access to “`<folder>`”" (", needed by `<file>`," when
  second-hand), with **Grant access…**, which opens
  **`FolderGrantPanel`**: the open panel at the suggested folder. A chosen
  folder that doesn't hold the file is refused with an alert; otherwise
  `LibraryAccess.grant(_:)` saves its bookmark and opens it, and every open
  document analyses again (`grantsVersion`). Settings
  (**`GrantedFoldersSection`**) lists every granted folder with **Remove**
  (`revoke(_:)`), which forgets it, closes its bookmark's scope and has
  documents analyse again. macOS keeps the access the open panel itself
  gave, at least until the app quits, so a removed folder may stay readable
  (checked 2026-11-27); Settings says so.
- **The permission rows** Settings and onboarding share are
  each a section wrapping a content view of plain values, so a preview pins
  every state: `OpenSCADSection`; `GrantedFoldersSection` over
  **`GrantedFoldersContent`** and **`GrantedFolderRow`** (each folder by
  **`HomeRelativePath`**, `~/…` inside the real home folder, else its full
  path, truncated in the middle, the full path on hover), with **Add
  Folder…** (`FolderGrantPanel.addFolder`, any folder, starting at
  `~/Documents`); **`OpenSCADLibrarySection`** over
  **`OpenSCADLibraryContent`**, for **`OpenSCADLibraryFolder`**
  (`~/Documents/OpenSCAD/libraries`: absent when `FileStatus` says missing,
  so hidden; granted through the first granted folder holding it; else
  **Grant Access…**, `FolderGrantPanel.ask(forLibraryFolder:)`); and
  `OpenSCADFeaturesSection` (`PermissionRowRulesTests`).
- **Onboarding** is a `Window` scene (**`OnboardingWindow`**, id
  `onboarding`) over **`OnboardingView`**: **`OnboardingWelcomeSection`**,
  then the four permission rows above, and Continue. Each row is a
  **`PermissionRow`**, whose raw value is stored, so never changes.
  **`OnboardingSeen`** keeps the rows seen under
  `onboarding.seenPermissions.v1`; the scene's `defaultLaunchBehavior` is
  `.presented` while any row is unseen, decided as the app launches. The
  welcome names the unseen rows as new, except on a first launch, when none
  were seen. However the window closes, every row is marked seen, keeping
  stored ones no case names. Continue, with no document open, shows the
  Open panel, as a launch without onboarding does. **Help › Permissions…**
  (**`OnboardingCommands`**) opens it again; Debug › Forget Onboarding
  clears the key (`OnboardingSeenTests`).
- **`LibraryAccess`**, one for the app, opens the granted folders' scopes,
  through their saved bookmarks, at launch and when granted, and keeps them
  open, and holds the **`LibraryContext`** every
  window analyses with: one `FileSourceLoader` (and its parse cache) and one
  `UsedFileCache`, searching `OPENSCADPATH`, the user library, and the chosen
  OpenSCAD's own libraries: `useOpenSCAD(_:)` builds a new context, its
  caches empty, and counts `contextVersion`, on which each window starts a
  new analyzer.
- **The column guide** (**`ColumnGuide`**), information never enforced: a
  token too long for any line (a long `use <…>` path or string) is shown
  past it like any code, with no exemption (`decide-long-tokens`; in the
  pinned libraries such tokens are rare: 375 strings in BOSL2, 5 paths in
  NopSCADlib, 1 string in MCAD, against 16,500 tokens that merely cross
  column 80). A preference under
  `editor.columnGuide.v1` (default 80; Settings, **`EditorSettingsView`**,
  offers 20–240), read live through `@AppStorage`. **`ColumnGuideView`**, a
  subview of the text view (**`SourceNSTextView`**, which keeps it above the
  views TextKit 2 adds to draw text in), placed by the coordinator from the guide's x to
  the right edge, the text's full height, draws only a line at the guide
  and lets clicks through; the background is never washed (a wash at 0.35
  left text at 74% brightness, too weak to see). The x is the guide's
  column in digit widths, which is exact for a monospaced font. Code past
  the guide is dimmed by its letters instead: coloring
  (`SourceTextCoordinator+Coloring`) sets each run's foreground color, its
  syntax color or the text color, to the alpha `editor.columnGuide.dim.v1`
  (default 0.5; Settings offers 20–100% in 5% steps, and 100% sets
  nothing), on the characters `ColumnGuide.pastGuide(in:lines:column:tabWidth:)`
  finds from the first that starts at or past the column, a column being a
  UTF-16 unit and a tab reaching its next stop, on the lines coloring
  reaches; the column, the dim and the tab width are part of the
  `ColoringKey`, so changing any recolors the view. The text soft-wraps at
  the view's edge.
- **Tab stops** (**`TabStops`**, `SourceTextCoordinator+TabStops`): a stop
  every `editor.tabWidth.v1` columns (default 4; Settings › Editor offers
  every width from 1 to 10), in digit widths, without end: AppKit's default was 12 stops
  28 pt apart, 3.48 columns in the editor font, and none past the 12th, so
  tabs ended between columns and the dimming disagreed with the guide's
  line. The style is a display attribute on every paragraph, as the view's
  `defaultParagraphStyle` reaches only text typed after it: set on the whole
  text when it is replaced or the font or width changes, and on the edited
  paragraphs after each edit (`markerRowsEdited`), so pasted or undone text
  has the stops shown now; a marked line's row is the same style with
  spacing (`TabStopsTests`, which lays tabs out at each width and checks
  their columns). The Tab key (`SourceTextCoordinator+SoftTabs`), when
  `editor.tabInsertsSpaces.v1` is on (the default; Settings › Editor),
  inserts `TabStops.spaces(at:width:)` through the text view in place of a
  tab, so one undo step, from the column the selection starts at; it comes
  last in `textView(_:doCommandBy:)`, after the completion list's and the
  placeholders' Tab, and an uneditable view inserts nothing
  (`SoftTabTests`).
- **Line markers**: a **`LineMarker`** is a message at a UTF-16 offset (its
  line is the marker's line), a **`LineMarker.Kind`** (error, warning,
  deprecated, the editor's own note, or echo), and an optional **`MarkerAction`**
  (a button's title and what it does). **`LineMarkers`**, plain logic, moves
  them with edits (after an edit they shift; inside edited text they move to
  its start until the next analysis replaces them) and groups them by line
  as **`LineMarkerGroup`**s, most severe first. The coordinator
  (`SourceTextCoordinator+Markers`, `setMarkers(_:)`) places a
  **`LineMarkerBadge`** (SwiftUI, in an `NSHostingView` above the text and
  below the guide's line, inset within a text row so neighbours don't touch)
  after the end of each line's last row when its ideal width (measured with
  `NSHostingController.sizeThatFits`, not `fittingSize`, which is the
  narrowest a truncating view can be, and rounded up: the measure rounds a
  fractional width down, enough to cut a message) fits before the view's
  right edge; its text is sized to the row (`textShareOfHeight`), so it
  never spills into a neighbour's;
  otherwise under the line, from where its text starts, its message wrapped
  to the room left. The space under the line is paragraph spacing as tall as
  the wrapped badge (`SourceTextCoordinator+MarkerRows`), a display attribute
  in the text storage, never a character or an undo step; only the lines
  whose spacing changes are touched (changing a paragraph's style makes
  TextKit lay it out again), and the spacing moves with edits (a row in the
  edited paragraph goes until markers are placed again). Only the marked
  lines in view are measured, laid out (`ensureLayout`; just after a resize
  a line's fragment may not exist yet) and given rows: a file can have
  thousands of marked lines (`gears.scad` copied out of BOSL2: 1,381 markers
  on 1,057 lines), and measuring each with its own `NSHostingController`
  on every scroll exhausted SwiftUI's attribute graph and aborted. Badges
  are measured through one reused controller (`badgeSizer`) and cached by
  what they show (`BadgeSizeKey`). They are placed again after each layout
  of the viewport, as coloring is, so they follow TextKit's real line
  positions rather than its estimates. `LargeFileScrollingTests` times
  scrolling and resizing `gears.scad` (Debug, 1,381 markers: a scroll step
  6.4 ms on average, 13.7 ms at most; a resize 14 ms) and checks every badge
  in view sits on its own line. The badge shows the most severe message,
  its action, the rest on hover, and "+N" opening a **`LineMarkerList`**.
  Each kind's rank (an echo lowest), symbol and tint are in
  `LineMarker.Kind+Style`; an echo is gray, with a speech-bubble symbol; a
  note, ranked below every OpenSCAD message and above an echo, is teal, with
  an info symbol.
  Debug builds have **Debug › Show Sample Markers** (`SampleMarkers`).
- **The editor's own messages as markers**: `EditorAnalysis.documentMarkers`
  turns an analysis's diagnostics (parser, scope, escapes, evaluation) for
  the document's own file into markers, each at the UTF-16 offset of its
  start in the text analysed, the same message at the same place once with
  its `count` (each pass of a loop that runs it), then the document's own
  echoes, likewise; an echo of differing values is a marker each. A message
  both analysis and evaluation find is one marker, analysis's, with the
  larger count, never their sum (`EditorDiagnosticsTests`). The badge and
  the list show `×N` after the message when the count is above one, apart
  from it so cutting the message short keeps the count. A message or echo in
  another file isn't shown. The window passes them to the editor
  as a **`MarkerFeed`** with the analyzer's `generation`, and the coordinator
  replaces its markers only when the generation changes, so markers it moved
  with edits since aren't reset on every update. Each marker carries its
  `cause` (where the problem is: a syntax error is shown at the token after
  it, so `Diagnostic.cause` keeps the failure's place) and its `stage`
  (analysis or evaluation).
- **A render's messages as markers** (**`RenderMarkers`**, pure, and
  `SourceTextCoordinator+RenderMarkers`): the window (which owns the
  `RenderModel`, passed to `RenderControls`) gives the editor a
  **`RenderMarkerFeed`** each finished render. Each message with a line
  becomes a `.render`-stage marker at the start of that line's code, placed
  on the text now through a `TextEdit` from the text rendered: a line
  before the change keeps its place, after it moves, touched by it is
  dropped. They are kept apart from the analysis's markers
  (`LineMarkers.messages` leaves them out, so settling never sees them) and
  added each time markers are set, except one an analysis marker of the same
  kind and words on its line already shows. An edit touching a marker's
  line, its ends included, drops it; one before it moves it. They last
  until the next render (`RenderMarkersTests`, `RenderMarkerEditorTests`).
- **The editor's own notes** (`EditorAnalysis+Notes`): an analysis keeps its
  `ScopeResolution.notedShadows()`, worked out with it off the main actor,
  and `shadowMarkers(rename:)` makes each a `.note` at its inner name, saying
  `note(for:)`, with **Rename…**. They are apart from `documentMarkers`, so
  nothing compared with OpenSCAD's log sees them (`ENGINEERING_LOCAL.md`); the
  window adds them to its `MarkerFeed`, and **Rename…** reaches the editor
  through `EditorNavigator.rename`, which the coordinator answers with
  `showRename(at:)` on the inner binding: the existing rename, which keeps
  the file's meaning and refuses while the analysis lags. `ShadowNoteTests`.
- **Settled messages** (`MarkerSettling`, plain logic; the coordinator's
  `+Settling`): a statement is closed when it ends with its own terminator
  (`SyntaxNode.isClosed`: its `;`, its block's `}`, or for `for`, `if`,
  `else`, modifiers and brace-less module bodies, the statement it ends in;
  `use` and `include` need none; a terminator the parser supplied doesn't
  count). The analysis lists every open statement and every unreadable
  stretch (an `error` node), and each syntax error's cause
  (`EditorAnalysis.settling`, worked out with it). The statement being
  typed is the innermost open one holding both the caret and the last
  edit's end: messages caused in it are held, and the markers shown in it
  before stay. While every syntax error is caused in it, evaluation can't
  run, so the last evaluation's markers (echoes, its messages) stay too.
  Everything else shows as each analysis lands, so a fixed error goes at
  once. Moving the caret settles the same analysis again, so leaving the
  statement shows what it held; a statement merely holding the caret (a
  file just opened, a click) isn't being typed. Once the text has changed
  since the analysis, a new one is coming and the caret is left to it.
- **`EditorStyle`** is how the text looks: font family (`nil` for the
  system's monospaced font, which is also the fallback, logged, when a
  family isn't installed), size, weight, slant, and text, background and
  caret colors, all system colors. **`EditorAppearance`** holds the style in
  use and is in the environment; replacing its style restyles every open
  editor. It isn't kept in settings yet.

## The spikes (`SCADEditor/Spike/`, Debug builds only)

The spikes compile only in Debug builds (`#if DEBUG`), shown in the
**Spikes** window, opened from the **Debug** menu (**`SpikesView`**).

The **Editor spike** tab shows a file in a TextKit 2 `NSTextView`, colored
through rendering attributes, the caret's bracket pair highlighted and fold
regions toggled from a list; each analysis is timed into a report
(`Application Support/Spike/EditorNative.txt`). It marks every view under the
text view for redisplay after recoloring, a diagnostic that relies on private
views. Results: `Spikes/EditorNative.md`.

### The render spike

The **Render spike** tab: locate OpenSCAD, then render a chosen
file (a single-file grant) or every `.scad` in a chosen folder (a folder
grant) with both backends, timing each. Findings are logged (category `spike`)
and appended to `Application Support/Spike/RenderCLI.txt` in the container.
Results: `Spikes/RenderCLI.md`.

## Planned

- **Editor window frames, reopening and tabs** — Tool: AppKit (`NSWindow` frames, `NSDocumentController`, native window tabbing), `UserDefaults`. Leaves: `window-frames`, `reopen-documents`, `window-tabs`.
- **About window** — Tool: AppKit's standard About panel. Leaves: `about-window`.
- **Lessons** — Tool: in-repo lesson files and Markdown, Foundation's Markdown parsing (to confirm), SwiftUI. Leaves: `decide-lesson-options`, `lesson-models`, `lessons-document`, `spike-markdown-blocks`, `lessons-window`, `help-menu`.
- **Language features** (coloring, presentation mode, folding, pairing, completion) — Tool: in-repo code. Leaves: `teaching-presentation`.
- **Navigation** (symbol menu, jump to definition) — Tool: in-repo code, reading the parse tree and scope resolution. Leaves: `jump-to-definition-cross-file`.
- **Refactoring and scope warnings** — Tool: in-repo code. Leaves: `refactor-cross-file`.
- **Rendering** — Tool: OpenSCAD, the user's own install, through its command-line tool. Leaves: `render-pipeline`.
- **Customizer presets** — Tool: Foundation's related file access for the sandbox (`NSIsRelatedItemType`, `NSFilePresenter`, `NSFileCoordinator`), an in-repo JSON writer in OpenSCAD's set-file format. Leaves: `spike-related-file`, `decide-presets`, `customizer-presets`.
- **Batch export from the app** — Tool: OpenSCAD's command line through `render-pipeline`, in-repo naming matching `Tools/scad-batch`. Leaves: `batch-script-install`.
- **OpenSCAD version compatibility** — Tool: in-repo code; reports are JSON files submitted as GitHub pull requests and rendered into a table. Leaves: `compat-predict`, `compat-report`, `compat-submit`, `compat-table`, `openscad-version-compat`.
- **Native preview and render diff** — Tool: ~Packages/MeshBooleanKit (built in `~Programming/3DBooleanRender`). Leaves: `engine-adopt`, `preview-evaluate`, `preview-boundary-coloring`, `preview-view`, `preview-diff`.
- **App settings** — Tool: `UserDefaults`. Leaves: `preview-setting`.
