// use brings in the library's modules and functions, but not its variables,
// and doesn't run its echo.

use <Library/Library.scad>

assert(twice(2) == 4);
assert(is_undef(librarySize));

part(twice(1));
