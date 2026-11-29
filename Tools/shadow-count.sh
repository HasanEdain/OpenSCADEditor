#!/bin/zsh
# Counts the variable shadows scope resolution finds in every .scad file under
# the folders given, by kind (`spike-shadow-count`, Spikes/ShadowCount.md):
# compiles Tools/ShadowCount with the app's language sources into
# build/shadow-count, then runs it.
# Usage: Tools/shadow-count.sh <folder>…
set -euo pipefail
repo="${0:A:h:h}"
out="$repo/build/shadow-count"
mkdir -p "$repo/build"
app="$repo/SCADEditor"
# The language sources and what they read files through, as Tools/analysis-bench.sh.
sources=(
    "$app"/Language/*.swift
    "$app"/Evaluation/*.swift
    ${(f)"$(ls "$app"/Libraries/*.swift | grep -v FolderGrantPanel)"}
)
swiftc -O -suppress-warnings -parse-as-library -swift-version 5 -default-isolation MainActor \
    -o "$out" "$repo/Tools/ShadowCount/main.swift" $sources
"$out" "$@"
