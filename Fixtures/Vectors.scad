// Vector literals, including nested and empty vectors.

a = 2;

assert([1, 2, 3] == [1, 2, 3]);
assert([1, 2] != [1, 2, 3]);
assert([] == []);

// Elements are expressions, evaluated when the vector is built.
assert([a, a + 1, a * 3] == [2, 3, 6]);

// A vector of vectors.
assert([[1, 2], [3]] == [[1, 2], [3]]);
assert([[1, 2], [3]] != [[1, 2], [4]]);

cube(1);
