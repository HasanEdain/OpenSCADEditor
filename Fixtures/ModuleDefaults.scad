// A module with default parameter values, called with and without them.
// Each call passes the values the module must receive as `expected`.

module part(a = 1, b = 2, expected) {
    assert([a, b] == expected);
    cube([a, b, 1]);
}

part(expected = [1, 2]);
translate([5, 0, 0])
    part(3, expected = [3, 2]);
translate([10, 0, 0])
    part(b = 4, expected = [1, 4]);
translate([15, 0, 0])
    part(3, 4, expected = [3, 4]);
