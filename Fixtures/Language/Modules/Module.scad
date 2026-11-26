// A module with parameters, called positionally and by name.
// Each call passes the values the module must receive as `expected`.

module block(width, depth, expected) {
    assert([width, depth] == expected);
    cube([width, depth, 1]);
}

block(2, 3, expected = [2, 3]);

// Named arguments bind by name, in any order.
translate([5, 0, 0])
    block(depth = 3, width = 2, expected = [2, 3]);

// A parameter the call leaves out is undef.
module probe(a, b) {
    assert(a == 1);
    assert(is_undef(b));
    cube(1);
}

translate([10, 0, 0])
    probe(1);
