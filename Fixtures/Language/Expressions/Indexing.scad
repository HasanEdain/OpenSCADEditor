// Indexing a vector, including a nested index.

v = [10, 20, 30];
m = [[1, 2], [3, 4]];
i = 1;

assert(v[0] == 10);
assert(v[2] == 30);
assert(v[i] == 20);
assert(v[i + 1] == 30);

// Indexing a vector of vectors.
assert(m[1] == [3, 4]);
assert(m[1][0] == 3);

cube(1);
