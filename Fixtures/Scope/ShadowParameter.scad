// A top-level variable and a module parameter with the same name.
// Inside the module the parameter wins; outside, the variable.

width = 10;

module part(width) {
    assert(width == 2);
    cube(width);
}

part(2);
assert(width == 10);
