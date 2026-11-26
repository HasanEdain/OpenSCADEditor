// A variable assigned inside an if block belongs to that block.

x = 1;

if (true) {
    x = 2;
    assert(x == 2);
    cube(x);
}

assert(x == 1);
