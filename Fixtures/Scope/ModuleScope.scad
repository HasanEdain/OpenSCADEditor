// A variable assigned inside a module body belongs to that module.

x = 1;

module part() {
    x = 5;
    assert(x == 5);
    cube(x);
}

part();
assert(x == 1);
