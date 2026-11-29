#!/bin/zsh
# Times each stage of the editor's analysis of a file in a Release (-O) build:
# compiles Tools/AnalysisBench with the app's language, evaluation, library
# and analysis sources into build/analysis-bench, then runs it.
# Usage: Tools/analysis-bench.sh [file.scad]   (default: BOSL2's gears.scad,
# fetched by Tools/fetch-libraries.sh)
set -euo pipefail
repo="${0:A:h:h}"
file="${1:-$repo/Libraries/BOSL2/gears.scad}"
out="$repo/build/analysis-bench"
mkdir -p "$repo/build"
app="$repo/SCADEditor"
sources=(
    "$app"/Language/*.swift
    "$app"/Evaluation/*.swift
    ${(f)"$(ls "$app"/Libraries/*.swift | grep -v FolderGrantPanel)"}
    "$app"/Editor/{BracketPairs,DocumentAnalysis,FoldRegion,FoldRegions,MultilineStatements,HighlightSpan,HighlightStyle,HighlightStyle+Lexical,LiveTokens,SyntaxHighlights,TextEdit}.swift
)
swiftc -O -suppress-warnings -parse-as-library -swift-version 5 -default-isolation MainActor \
    -o "$out" "$repo/Tools/AnalysisBench/main.swift" $sources
"$out" "$file"
