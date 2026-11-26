// At top level, the last assignment to a name holds for the whole scope,
// even for uses written before it.

x = 1;
assert(x == 2);
x = 2; // expect: WARNING (x overwritten)

cube(1);
