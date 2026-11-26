// include brings in everything in the library, as if it were written here:
// its modules, functions and variables, and its echo runs.

include <Library/Library.scad>

assert(twice(2) == 4);
assert(librarySize == 3);

part(librarySize);
