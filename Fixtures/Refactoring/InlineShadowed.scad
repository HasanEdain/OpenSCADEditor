// `size` reads `width`, and the module that uses `size` has its own
// parameter named `width`. Here `size` is the top-level 20. Inlining it as
// `width * 2` inside the module would read the parameter instead and give 2,
// so inline must refuse.

width = 10;
size = width * 2;

module part(width) {
    assert(size == 20);
    cube(size);
}

part(1);
