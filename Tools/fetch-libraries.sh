#!/bin/zsh
# Fetches each library in Tools/libraries.txt at its pinned commit into
# Libraries/<name>, for the parser's library check (LibraryParseTests). Run it
# from a shell: the tests run in the app's sandbox, which has no network.
# A library already at its pin is left alone; one at another commit is
# fetched again. Exits non-zero, naming the library, if a fetch fails.
set -euo pipefail
repo="${0:A:h:h}"
list="$repo/Tools/libraries.txt"
target="$repo/Libraries"
mkdir -p "$target"
grep -v '^#' "$list" | while read -r name url commit; do
    [[ -z "$name" ]] && continue
    dir="$target/$name"
    if [[ -d "$dir/.git" ]] && [[ "$(git -C "$dir" rev-parse HEAD 2>/dev/null)" == "$commit" ]]; then
        echo "$name: at $commit"
        continue
    fi
    rm -rf "$dir"
    git init -q "$dir"
    git -C "$dir" remote add origin "$url"
    if ! git -C "$dir" fetch -q --depth 1 origin "$commit"; then
        echo "$name: couldn't fetch $commit from $url" >&2
        exit 1
    fi
    git -C "$dir" checkout -q --detach FETCH_HEAD
    echo "$name: fetched $commit"
done
