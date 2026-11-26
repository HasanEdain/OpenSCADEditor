// $fn set at top level, overridden in a call, and read inside a module that
// doesn't take it as a parameter. A $ variable passes down through calls.

$fn = 20;

module part(expected) {
    assert($fn == expected);
    sphere(1);
}

module wrapper(expected) {
    part(expected);
}

part(20);
translate([3, 0, 0]) part($fn = 8, 8);
translate([6, 0, 0]) wrapper($fn = 8, 8);
assert($fn == 20);
