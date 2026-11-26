// A custom $ variable: unset at top level, set in a call, and read inside
// modules it passes through.

module box() {
    assert($size == 3);
    cube($size);
}

module wrapper() {
    box();
}

box($size = 3);
translate([5, 0, 0]) wrapper($size = 3);
assert(is_undef($size));
