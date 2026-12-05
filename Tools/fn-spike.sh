#!/bin/zsh
# How facet settings trade render time against smoothness, for
# `spike-fn-speed`: renders each model once per setting, as SCADEditor does
# (Manifold, binary STL), overriding the file's own $fn, $fa and $fs from
# the command line (-D is applied after the file's top-level assignments,
# so it wins over them, though not over a $fn passed in a call), and
# writes a picture of each so the curves can be judged by eye.
#
# Usage: Tools/fn-spike.sh <output folder> <model.scad>...
# Each render stops after FN_SPIKE_LIMIT seconds (default 120) and reads
# "timeout"; FN_SPIKE_SETTINGS (space-separated) replaces the settings;
# FN_SPIKE_ENABLE names experimental features to enable, for a model that
# needs them (e.g. "import-function object-function").
# Prints CSV: model,setting,seconds,triangles. Pictures go in the output
# folder as <model>-<setting>.png. Nothing is written into the models' folders.

set -u
openscad=${OPENSCAD:-/Applications/OpenSCAD.app/Contents/MacOS/OpenSCAD}
out=${1:?usage: fn-spike.sh <output folder> <model.scad>...}
shift
mkdir -p "$out"

# Fixed facet counts, then $fa/$fs pairs (OpenSCAD's default first),
# which scale facets with size.
settings=(${=FN_SPIKE_SETTINGS:-fn=12 fn=24 fn=36 fn=48 fn=64 fn=100 fn=150 fa=12,fs=2 fa=6,fs=0.5 fa=4,fs=0.3 fa=2,fs=0.2 fa=1,fs=0.1})
limit=${FN_SPIKE_LIMIT:-120}
enables=()
for feature in ${=FN_SPIKE_ENABLE:-}; do enables+=(--enable=$feature); done

# Runs a command, stopping it after $limit seconds (macOS has no `timeout`).
limited() { perl -e '$SIG{ALRM} = sub { kill "TERM", $pid; exit 124 }; alarm shift; $pid = fork; if (!$pid) { exec @ARGV } waitpid $pid, 0; exit $? >> 8' "$limit" "$@" }

now() { perl -MTime::HiRes=time -e 'printf "%.3f", time' }

echo "model,setting,seconds,triangles"
for model in "$@"; do
    name=${model:t:r}
    for setting in $settings; do
        if [[ $setting == fn=* ]]; then
            defines=(-D "\$fn=${setting#fn=}")
        else
            fa=${${setting#fa=}%%,*}; fs=${setting##*fs=}
            defines=(-D '$fn=0' -D "\$fa=$fa" -D "\$fs=$fs")
        fi
        stl="$out/$name-$setting.stl"
        started=$(now)
        limited "$openscad" --backend=manifold --export-format=binstl $enables $defines -o "$stl" "$model" 2>/dev/null
        case $? in
            0) ;;
            124) echo "$name,$setting,timeout,"; rm -f "$stl"; continue ;;
            *) echo "$name,$setting,failed,"; rm -f "$stl"; continue ;;
        esac
        seconds=$(perl -e "printf '%.2f', $(now) - $started")
        # A binary STL is an 84-byte header and count, then 50 bytes a triangle.
        triangles=$(( ($(stat -f %z "$stl") - 84) / 50 ))
        limited "$openscad" --backend=manifold --render --viewall --autocenter --imgsize=800,600 $enables $defines \
            -o "$out/$name-$setting.png" "$model" 2>/dev/null
        rm -f "$stl"
        echo "$name,$setting,$seconds,$triangles"
    done
done
