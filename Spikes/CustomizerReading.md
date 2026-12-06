# Spike — how OpenSCAD reads customizer parameters

**Question:** exactly which assignments does OpenSCAD 2026.10.31 offer as
customizer parameters, and what does each comment do, so the editor's reader
(`customizer-read`) can match it? (2026-12-06; each case below is a probe in
`CustomizerReaderTests`, run against OpenSCAD's `--export-format=param`.)

**Answer:** the rules below, several of them surprising. Every one is kept,
since OpenSCAD is the oracle.

## Which assignments are parameters

- Top-level assignments of a **literal**: a number (hex too, `0x10` is 16; a
  negative literal), `true`/`false`, a string, or a vector of numbers only.
  `2 * 3`, `b = a`, `[1, "a"]`, `[[1]]` and `undef` are not parameters.
- Only those **before the file's first `{`** outside a comment. A brace in a
  *string* counts (after `s = "{";` neither `s` nor anything later is a
  parameter); one in a comment doesn't. A module defined without braces, a
  function, and a list comprehension don't stop them; `if (…) { }` does.
- `$` variables are parameters (`$fn = 12;`).
- A name assigned again is the **last assignment, whole** (value, comment,
  group, caption), in the first one's place in the list.
- A file with a syntax error exports **nothing**.

## Comments

- **Caption:** the line comment directly above; with two lines above, only
  the last. A blank line between, or a block comment above, gives none.
- **Groups:** `/* [Name] */` starts a group, the name trimmed
  (`/* [ Spaced Group ] */` is "Spaced Group"); until the first one, the group
  is "Parameters". **Any other block comment ends the group**: what follows has
  no group at all. `[Hidden]` leaves out what follows until the next block
  comment. A block comment on an assignment's own line
  (`k = 1; /* [0:5] */`) is a group too, named "0:5", for what follows.
- **Annotation:** the line comment on the assignment's own line, trimmed, is
  `[…]` exactly (`// [1,2,3] trailing words` and `// comment [1:5]` are not
  annotations), or a number alone.

## Controls

| Value | Comment | Control |
| --- | --- | --- |
| number | none | spinbox, step 1 (a fraction too) |
| number | `// 0.5` | spinbox, step 0.5 |
| number | `[max]`, `[min:max]`, `[min:step:max]` | slider; min 0 and step 1 when not written |
| number | `[a, b:Label, "c"]` | dropdown; numbers and strings may mix |
| string | `// 8` | text, at most 8 characters |
| string | `[…]` list | dropdown |
| boolean | anything | checkbox |
| vector | `[min:max]` | a slider per number |
| vector | a list or a lone number | fields, no step |

- A dropdown whose list lacks the initial value gets it **added first**,
  named as OpenSCAD writes the value (`7`).
- A slider whose initial value lies outside it is **widened** to hold it, an end
  the comment wrote only: `[10:20]` with 5 gives min 5; `[-5]` with -2 gives
  max -2 but keeps the implied min 0. The export warns
  (`Parameter "a": value 5 is below the declared minimum 10, adjusting minimum
  value`); a render doesn't.
