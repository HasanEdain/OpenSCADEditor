// A module that calls another, passing on a value it derives.

module inner(size) {
    assert(size == 6);
    cube(size);
}

module outer(half) {
    inner(half * 2);
}

outer(3);
