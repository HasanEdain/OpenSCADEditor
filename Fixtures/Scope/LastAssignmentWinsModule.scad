// Inside a module, the last assignment to a name holds for the whole body.

module part() {
    x = 1;
    assert(x == 2);
    x = 2; // expect: WARNING (x overwritten)
    cube(x);
}

part();
