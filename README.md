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

| Feature | Introduced | Changed |
| --- | --- | --- |
| Syntax coloring, with a projector-friendly presentation mode for classes | Planned | |
| Code folding and bracket pairing | Next | |
| Completion that knows your variables, modules, and the built-ins | Next | |
| Refactoring: rename, extract into a module or function, inline a variable | Next | |
| Surround statements with a transform or module call, never regrouping them in a way that changes the model | Next | |
| Warnings where a name's meaning changes with scope | Next | |
| Live 3D view of the model | Planned | |
| Errors show cleanly, associated with their location | Planned | |
| Customizer parameters as native controls | Next | |
| Render every variant of a model to its own file in one batch | Next | |
| Renders use the experimental features you turn on in OpenSCAD's own Preferences | Next | |
| Instant native preview of core shapes, no OpenSCAD needed | Planned | |

## Getting started

The first launch begins with a short welcome that explains each thing
SCADEditor asks permission for, and why: where OpenSCAD is installed, the
folder your projects live in, so files they `use` or `include` open without
asking, OpenSCAD's own library folder when you have one, and OpenSCAD's own
preferences, for its experimental features. Each can be granted there or
skipped, and is asked for again only when something needs it; **Help ›
Permissions…** shows the welcome again, and a later version that asks for
something new shows it once more, saying what's new. It then opens a set of lessons that build a printable, parametric
storage system step by step, from a single cube to containers of your own
shape, layout, compartments, lid and pull, each lesson adding one idea of the
language. Open
any lesson to get your own copy, saved where you choose, to edit and print; the
lessons themselves never change. **Help › Open Lessons** brings them back, and
**Help › OpenSCAD Cheat Sheet** opens the language's quick reference. Editing
needs nothing else installed.

SCADEditor opens and saves your `.scad` files exactly as they are, nothing
added. OpenSCAD stays the app your `.scad` files open in; choose SCADEditor
from **Open With**, or open files from SCADEditor itself.

A column guide marks where lines should end (80 characters unless you change
it in Settings); code past it is dimmed, keeping its colors, so you can see
what would have to move (Settings sets how much, or turns it off). Tabs
end on whole columns, every 1 to 10 as Settings sets (4 unless you change
it), so the dimming starts exactly at the guide on tab-indented lines too.
Pressing Tab inserts spaces to the next stop, one ⌘Z taking them back,
unless you turn that off in Settings; tabs already in a file stay tabs. The guide
is information, never a rule: a path or string too long for any line is
dimmed like the rest. ⌘F finds in the file, and Find and Replace (⌥⌘F)
replaces, one match or all of them, each undone in one step. Long lines wrap at the window's edge on screen only: SCADEditor never
reformats or rewraps your file.

Code is colored as you type: comments, strings, numbers and keywords at once,
your own modules and functions and OpenSCAD's built-ins a moment later, once
the file is understood. Color is never the only cue: comments and strings
carry their own marks, and text OpenSCAD can't read has a dotted underline,
so it can't be taken for a string even with red–green color blindness. The bracket
beside the caret and its partner are highlighted, in light and dark mode,
even while you type. Typing `(`, `[`, `{` or `"` adds its partner after the
caret (or around a selection), unless code follows right after; typing the
closer steps past it, and one ⌘Z takes both away.

To wrap a statement in a transform, put the caret at its start and type
the call and `{`: `rotate([0, 0, 45]) {` before `cube(10);` puts the cube on
its own line, indented, with the `}` after it. It works on a statement of
any size, a block or a chain included, so wrapping again and again builds
up the nesting. Refactor › Surround With… (⌃⌥⌘S, or right-click) does the
same from a list of the modules that take children, OpenSCAD's and your
own, with their arguments ready to fill in. With nothing selected it wraps
the statement holding the first bracket after the caret, or after where
you clicked, and the list says which; select several whole statements to wrap them
all, such as a cube and a cylinder to make a `difference()` of them, or a
difference's holes to move them together. It won't group parts in a way
that changes the model (a difference's first part with the ones cut from
it, or any of an `intersection()`'s or an `intersection_for`'s), and says
why. With OpenSCAD's
`lazy-union` feature on, it follows that too: a `for`'s or an `if`'s parts
belong to the call around them, and the file's top-level parts stay
separate objects, so neither is grouped. One ⌘Z undoes either.

Each line's number is shown in the gutter beside it, the caret's line
brighter than the rest; a wrapped line has one number, and folded lines are
skipped. Click a number to select its line, drag down the numbers to select
several, or shift-click to extend the selection; a folded block's number
selects the whole block and leaves it folded. Settings can turn the numbers
off.

As you type a name, a list of what can go there opens below it after a
short pause (or at once with Edit › Complete, ⌥Esc): your own modules, functions and
variables first, then OpenSCAD's built-ins, only those in scope where you
are typing, each with what it is and where it is defined. Keep typing to
narrow it, choose with ↑ and ↓, and press Return or Tab to complete the
name, or Esc to close the list. Nothing is offered in comments or strings.
Completing a module or function writes its call, its arguments ready to
fill in: `cube([x, y, z])`, `cylinder(h, r1, r2)`, or your own module's
parameters. The first is selected; type over it, and Tab (or Shift-Tab)
moves to the next. One ⌘Z takes back the whole call.

The toolbar's definitions menu names the module, function or variable the
caret is in, and lists the file's own definitions in order, those inside a
module indented under it; choose one to go to it. Navigate › Show
Definitions (⌃6) opens the same list at the caret, and typing picks one.
⌘-click a name, or press ⌃⌘J with the caret on it, to jump to its
definition, the one OpenSCAD would use; holding ⌘ underlines the name under
the pointer. A built-in, a name from a library, or one defined nowhere
shows a note saying where it comes from instead. Navigate › Go Back (⌃⌘←)
returns to where you jumped from.

Refactor › Rename Symbol… (⌃⌘R), or Rename Symbol… when you right-click a name, renames a module, function or variable and every
use of it, and nothing else: a same-named one in another module is left
alone, and a parameter's named arguments are renamed with it. With the
caret on the name it is already chosen; otherwise type it, and the field
completes from the file's own definitions. The popover says how many places
will change, or why the rename can't be made without changing what the
model means (a name already used there, a built-in's name, one a library
defines). One ⌘Z undoes the whole rename and puts the selection back.

Any bracketed block, list or argument list that spans lines, any `/* */`
comment, and any statement that spans lines (a function's expression, a
long assignment, a module without braces) folds away: click its triangle in the gutter (shown while
the pointer is over the gutter, and always on a folded block), or use
View › Fold (⌥⌘←), Unfold (⌥⌘→), Fold All and Unfold All. A folded block
shows how many lines it hides; click Unfold there to open it. Moving the
caret into a fold, or editing it, opens it, so nothing changes out of
sight; Find reaches folded text too, opening only the fold that holds the
match it lands on, while Find All selects every match and leaves folds
closed. Folds are never saved in the file.

Settings › Colors lets you choose each color, for light and dark mode
separately, with a light and a dark sample model above the colors showing
them as you pick; a color that would be hard to
read is flagged with its contrast, and Restore Defaults brings back the
standard colors.

Settings › Shortcuts lists every command's key as it is now, menu by menu,
and the keys the editor reads itself (F5, Tab between placeholders,
⌘-click). Shortcuts are changed where macOS changes any app's: in System
Settings › Keyboard › Keyboard Shortcuts… › App Shortcuts, by the command's
name as the list shows it; the tab says how, with a button that opens System
Settings, and shows a changed key as soon as you come back.

As you type, problems are marked at the end of their lines: syntax errors,
unknown names, failed asserts, arguments a module or function doesn't take
(the built-in ones' included), values a built-in module can't use (a
`translate` that isn't two or three numbers, a colour OpenSCAD doesn't know),
as OpenSCAD warns of them. What each `echo` prints appears beside it
too, as in OpenSCAD's console. A message that comes again each time a loop
runs is marked once, with how many times it came (×100); an `echo` printing a
different value each time shows each one. After a render, what OpenSCAD itself
said about your file is marked on its lines too, until the next render or
until you edit that line; what it said about the model as a whole is counted
under the editor ("2 warnings"), and clicking the count lists them. A statement you're still typing isn't flagged
until you finish it with its `;` or `}`, or move on; fix a finished line and
its mark goes at once.

Full rendering uses OpenSCAD 2026.10.31, installed separately. Render (in the
toolbar, or Model › Render, F6) renders what is in the editor now, saved or
not, with the files it uses and imports read from beside it as usual; Stop
ends a long render, and a line under the editor says how it went, with
OpenSCAD's own message when it failed. The model appears beside the editor,
below it, or in one Render window that every file shares: a small chooser in
the window's toolbar, or Settings › Editor › Model View, picks which for
every window, and the divider between editor and model drags. The Render
window, titled with its file, shows whichever file rendered last, keeping its
angle and zoom as one model replaces another; a render opens it if it's
closed, it keeps its size and place, and if it was open when you quit, it
opens again with your first file. In the model view,
drag to turn the model, zoom with the buttons or a trackpad pinch, slide it with
a two-finger drag, or look along X, Y or Z; Home and Fit centre it again. The X, Y
and Z axes run through the model's origin with a ruler along them, over a
grid on the X/Y plane; the ruler's numbers step by tens as you zoom, thin
out where an axis recedes, and the model hides whatever is behind it.
Settings › Editor › Model View shows or hides the axes and the grid and
picks their colors (white to start). A render
that fails or makes nothing leaves the last model there, dimmed and marked
out of date; the Render window instead shows no model, with the reason under
it, until the file renders. The first time you press Render,
SCADEditor explains why it needs OpenSCAD and lets you choose where it is
installed, or links you to where to download it. Another version is refused with a message naming the
one needed; a newly downloaded copy that macOS still blocks is explained, with
how to clear it. Settings › Editor shows which OpenSCAD renders and lets you
change it. Everything else works without OpenSCAD.

Renders use the experimental features you turn on in OpenSCAD's own
Preferences › Features, such as reading a JSON file with `import()`, so a
file renders here as it does in OpenSCAD; there is no second list to keep
in step. macOS lets SCADEditor read OpenSCAD's preferences only with your
permission: the first-launch welcome offers it, and a render that needs a
feature asks once, if you haven't already answered, opening that one file
already selected. Without it, renders use none of them, and a render that
needed one says so. Settings shows the permission and lets you remove it.
SCADEditor reads the features as it opens, so a change in OpenSCAD's
Preferences takes effect the next time you open SCADEditor. Settings also
marks any enabled feature the editor itself doesn't follow yet, leaving out
those that change nothing it shows; its warnings
then are the ones OpenSCAD gives without it. The editor follows `import()` of
a JSON file, reading it as OpenSCAD does, through the folders you've granted,
`object()` and `has_key()`, building and asking about objects as
OpenSCAD does, with its warnings, the `roof()` module, vector swizzles
(`v.w`, `c.rgb`, `v.yx`), and `lazy-union`'s grouping in Surround With and
Extract. While a feature is on, its built-ins (`import()`, `object()`,
`has_key()`, `roof()`) are treated like OpenSCAD's others: colored,
completed, shown as built-in by Go to Definition, and refused as a new name
by Rename and Extract.

The status line also says how long after OpenSCAD the model reached the
screen; most models are there a tenth of a second later. For smooth curves
that stay quick, put `$fa = 6; $fs = 0.5;` at the top of a model while you
work, and something finer, such as `$fa = 2; $fs = 0.2;`, for the final
print. These scale the facets with size, where a fixed `$fn` gives a 2 mm
hole as many as a 200 mm cylinder. Facets are seldom what makes a render
slow, though: on real models, every setting short of the very finest added
under a tenth of a second to the coarsest one's time, and a model that took
45 seconds took 45 at every setting. When a render is slow,
look at booleans repeated in a loop, `hull()` and `minkowski()` over many
shapes, and imported meshes cut many times.

### Customizer

The customizer sits beside the editor (View › Show Inspector, ⌃⌘I, or the
toolbar button) with a control for each of the file's parameters, read exactly
as OpenSCAD's own customizer reads them: the values assigned at the top of the
file, before its first `{`, grouped under their `/* [Section] */` headings and
captioned by the comment above them. `width = 40; // [10:5:100]` is a slider
that stops only at 10, 15, 20 and so on; `size = 2; // [1:Small, 2:Medium]` is
a menu; `true` is a checkbox; a string is a text field; a list of numbers gets
a field for each. Moving a control changes the value in your file, as if you had
typed it, and one ⌘Z takes back a whole drag. Nothing renders until you press
Render. While you're typing a half-finished line, the controls keep showing the
last complete reading.

The customizer's values can be kept as named presets, in the same file
OpenSCAD's own customizer uses (`box.json` beside `box.scad`), so OpenSCAD
and SCADEditor share them. Save as Preset… names the values the controls
show; choosing a preset writes its values into your file, as if you had moved
each control, and one ⌘Z takes them all back. You never need OpenSCAD's own
window to make variants to export.

Every variant in a parameter-set file, the kind OpenSCAD's customizer saves,
renders to its own file in one batch, from the app or from a script you can
run yourself. Each file is named after its set: `1/8in` becomes
`1-8in.stl`, a `/`, `:` or line break turning into `-` while spaces and
accents stay. STL is written binary unless you choose otherwise. If two sets
would land in the same file (`small` and `Small` do on a Mac, and so do
`ß` and `ss`), a name is empty, holds a NUL character, starts with `.`
(Finder would hide its file) or is too long for a file name, or a set file
names one set twice, the batch says which and renders
nothing, rather than overwrite or hide a variant. A set file OpenSCAD itself
couldn't read (a trailing comma, a comment, `NaN`) is refused the same way,
since OpenSCAD would quietly render every variant with the model's defaults.

In the app, Model › Export Variants… lists the presets kept beside your
model (`box.json` for `box.scad`), saved in SCADEditor or OpenSCAD, or in one
you open, each checked. Choose the formats (binary STL, ASCII STL, 3MF,
OFF, OBJ, WRL) and a folder, and Export renders what's in the editor, as
Render does, unsaved edits included, showing each file's progress and any
set that fails with OpenSCAD's error while the rest carry on; Stop ends it,
leaving only the files already written. If files of the same names are in
the folder already, it names them and asks before replacing them. If the
app can't read the set file, it asks for its folder, as it does for a file
your model uses.

To export just the model, Model › Export STL saves your file and renders
it to an STL, so the STL is always made from exactly what's saved. The
first time, it asks where to put it, suggesting `box.stl` beside
`box.scad`; after that it remembers, and each export replaces that file
without asking, so you can export again after every change. If the file
has been moved or deleted, it asks again. A new file is saved first,
wherever you choose. The STL is binary, with the same experimental
features your renders use, and a failed export shows OpenSCAD's error just
as Render does.

The script is `scad-batch model.scad sets.json folder`. Give `--format`
once for each format you want (`--format stl --format 3mf` writes both for
every set), `--jobs` for how many sets render at once, and `--list` to see
the file names it would write without rendering anything. A set that fails
to render is reported with OpenSCAD's error, and the others still render.
It turns on the experimental features you've turned on in OpenSCAD's own
Preferences, as the app's renders do, and says which. It needs nothing
beyond macOS and OpenSCAD 2026.10.31.

### Libraries and the files a model uses

A model that `use`s or `include`s other files (its project's parts, or a
library such as BOSL2) needs SCADEditor to be allowed to read them; macOS lets
an app read only what you've opened or granted. The first time a model reaches
for a file it can't read, the line is marked with what's missing and a
**Grant access…** button; when the file is one that a file your model uses
reaches for, your model's line leading to it is marked, naming both. A JSON
file read with `import()` is asked for the same way, on the line that reads
it, when OpenSCAD's `import-function` feature is on. A file
your model reads as it renders, such as one it `import()`s, is asked for under
the editor once a render couldn't read it, and granting renders again. It opens at the folder that holds both your model
and that file, so one grant usually covers the whole project. Your OpenSCAD
library folder is asked for the same way, the first time a model uses it.
Granted folders are remembered, and Settings lists them, each by its path
from your home folder, so you can remove one; Add Folder… there grants the
folder your projects live in up front, so you're never asked while working,
and OpenSCAD's own library folder has a row of its own when you have one. Removing a folder makes SCADEditor forget it; macOS itself may still let
SCADEditor read a folder you once chose, at least until you quit.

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
  rename one of them so the code says what you meant. A variable that hides
  another of the same name (a module's parameter named like a variable
  outside it, or a `let` or loop variable reusing an outer name) gets a quiet
  note of its own, apart from OpenSCAD's warnings: what it hides and where,
  and **Rename…** to give it a name of its own. Where the new value is made
  from the one it hides, as in `let(size = size + 1)`, nothing is noted:
  that is on purpose. `$` variables such as `$fn` are never noted; setting
  one inside is how you change it for what you call.
- **Rename apart.** Assign a variable twice in one scope and OpenSCAD warns
  that the first was overwritten: the last assignment wins everywhere, even
  before it is written, so `x = 1; x = x + 1;` doesn't make 2. The warning
  offers **Rename…**: the assignments before it, and the uses up to it
  (its own value included), take a new name (`x_1` is suggested), so they
  mean the earlier value again. Since that changes what your model does,
  the popover says which lines change and which value they'll use, and the
  button reads **Rename and Change Meaning**. One ⌘Z undoes it.
- **Extract.** Select whole statements, or one whole expression, and choose
  Refactor › Extract… (⌥⌘E, or Extract… when you right-click a selection).
  Statements become a module and an expression becomes a function, defined
  at the top of the file just before the code it came from, and the
  selection is replaced by a call to it. Variables the new definition
  couldn't otherwise see are passed by name (`part(depth = depth, r = r)`);
  one set to a plain value, like `depth = 5;`, also becomes the parameter's
  default. The popover suggests `part` or `value` and shows the definition
  it will make, or why it can't: a selection that cuts a statement in half,
  that defines a module, that uses `children()`, that sets a variable used
  later, or that takes parts together in a way that changes the model (a
  `difference()`'s first part with the ones cut from it, or several of an
  `intersection()`'s); a difference's holes extract together.
  One ⌘Z undoes it.
- **Inline.** Put the caret on a variable, where it's set or where it's
  used, and choose Refactor › Inline (⌥⌘I, or Inline when you right-click
  it): every use takes its value and the assignment goes, all as one ⌘Z.
  Brackets are added only where the value needs them, so `w = a + 1` makes
  `(a + 1) * 2` but `cube(a + 1)`. When it can't, a note says why: the
  variable is set twice, is a parameter or loop variable, is a `$`
  variable, echoes or asserts in its value, or its value would mean
  something else where it's used.
- **Extract** and **inline** refuse a change that would alter what your model
  means.

Every change, a refactoring or a slider drag included, undoes in a single step.
