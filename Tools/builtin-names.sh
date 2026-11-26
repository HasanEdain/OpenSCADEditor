#!/bin/zsh
# Asks the installed OpenSCAD which candidate names are built in: modules,
# functions, $ variables and constants. A candidate is built in when using it gives no
# "Ignoring unknown …" warning. Prints the built-in names, one category per
# line, for SCADEditor/Language/BuiltinNames.swift; rerun after a pin bump.
#
# Usage: Tools/builtin-names.sh

emulate -L zsh
setopt err_return no_unset pipe_fail

readonly OPENSCAD=/Applications/OpenSCAD.app/Contents/MacOS/OpenSCAD

readonly MODULES=(cube sphere cylinder polyhedron square circle polygon text import surface
    translate rotate scale resize mirror multmatrix color offset minkowski hull union difference
    intersection render children echo assert linear_extrude rotate_extrude projection group
    intersection_for roof fill debug assign child parent_module textmetrics)
readonly FUNCTIONS=(abs sign sin cos tan acos asin atan atan2 floor round ceil ln log pow sqrt exp
    min max norm cross len concat lookup str chr ord search version version_num parent_module
    is_undef is_bool is_num is_string is_list is_function is_object rands object has_key
    textmetrics fontmetrics import dxf_dim dxf_cross cube sphere)
readonly SPECIALS=('$fn' '$fa' '$fs' '$t' '$preview' '$children' '$vpr' '$vpt' '$vpd' '$vpf'
    '$parent_modules')
readonly CONSTANTS=(PI INF NAN E TAU)

scratch=$(mktemp -d)
trap 'rm -rf "$scratch"' EXIT

# Runs one probe file and prints the names OpenSCAD called unknown.
unknown() {
    "$OPENSCAD" -o "$scratch/out.csg" "$scratch/probe.scad" 2>&1 \
        | sed -n -E "s/^WARNING: Ignoring unknown $1 [\"']([^\"']+)[\"'].*/\\1/p" | sort -u
}

builtins() {
    local category=$1 kind=$2; shift 2
    local missing=$(unknown $kind)
    local found=()
    for name in "$@"; do
        print -r -- "$missing" | grep -qxF -- "$name" || found+=("$name")
    done
    print -r -- "$category: ${(j: :)found}"
}

# One file per name: a call that fails (import() with no file) can stop the
# run, so the names after it would never be checked.
one_by_one() {
    local category=$1 kind=$2 template=$3; shift 3
    local found=()
    for name in "$@"; do
        print -r -- "${template//NAME/$name}" >"$scratch/probe.scad"
        [[ -z "$(unknown $kind)" ]] && found+=("$name")
    done
    print -r -- "$category: ${(j: :)found}"
}
one_by_one modules module 'NAME();' $MODULES
one_by_one functions function 'x = NAME();' $FUNCTIONS
# $ variables are read inside a module, so $children is in scope.
{ print -r -- "module probe() {"; for name in $SPECIALS; do print -r -- "  echo($name);"; done
  print -r -- "}"; print -r -- "probe();"; } >"$scratch/probe.scad"
builtins specials variable $SPECIALS
{ for name in $CONSTANTS; do print -r -- "echo($name);"; done } >"$scratch/probe.scad"
builtins constants variable $CONSTANTS
