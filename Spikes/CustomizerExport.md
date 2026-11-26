# Spike — OpenSCAD's customizer export

**Question:** can OpenSCAD 2026.10.31 export its own reading of a file's
customizer annotations, so a *Customizer* fixture's answer comes from OpenSCAD
rather than being written by hand? (`spike-customizer-export`, 2026-11-26)

**Answer: yes.** `--export-format=param` writes it as JSON:

```sh
OpenSCAD --export-format=param -o probe.json probe.scad
```

## The probe

```openscad
/* [Size] */
// Box width
width = 10; // [0:5:50]
height = 4; // [1:20]

/* [Style] */
shape = "box"; // [box, round, "rounded box"]
count = 2; // [1:One, 2:Two, 3:Three]
show = true;
label = "hi"; // 8

/* [Hidden] */
secret = 3;

cube([width, 1, height]);
```

## What it exported

```json
{"parameters":[
 {"caption":"Box width","group":"Size","initial":10.0,"max":50.0,"min":0.0,"name":"width","step":5.0,"type":"number"},
 {"group":"Size","initial":4.0,"max":20.0,"min":1.0,"name":"height","step":1.0,"type":"number"},
 {"group":"Style","initial":"box","name":"shape","options":[{"name":"box","value":"box"},{"name":"round","value":"round"},{"name":"rounded box","value":"rounded box"}],"type":"string"},
 {"group":"Style","initial":2.0,"name":"count","options":[{"name":"One","value":1.0},{"name":"Two","value":2.0},{"name":"Three","value":3.0}],"type":"number"},
 {"group":"Style","initial":true,"name":"show","type":"boolean"},
 {"group":"Style","initial":"hi","maxLength":8,"name":"label","type":"string"}
],"title":"probe"}
```

## What it shows

- **Every annotation kind comes through:** a slider's `min`/`max`/`step`, a
  dropdown's `options` (labelled or not), a string's `maxLength`, the
  `/* [Section] */` as `group`, and the comment line above as `caption`.
- **Defaults are filled in:** `[1:20]` gets `step` 1.
- **`/* [Hidden] */` parameters are left out** entirely (`secret` is absent).
- **Numbers are written as floats** (`10.0`), so a comparison must compare
  values, not text.
- **The output carries no path:** the `title` is the file name without its
  extension, so it holds no personal data.
