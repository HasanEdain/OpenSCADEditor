// List comprehensions: every generator form.

// for over a range, and over a list.
assert([for (i = [0:3]) i * i] == [0, 1, 4, 9]);
assert([for (v = [5, 6]) v + 1] == [6, 7]);

// if filters elements; if/else chooses between them.
assert([for (i = [0:5]) if (i % 2 == 0) i] == [0, 2, 4]);
assert([for (i = [0:3]) if (i < 2) "a" else "b"] == ["a", "a", "b", "b"]);

// each splices a list in, instead of nesting it.
assert([for (v = [[1, 2], [3]]) each v] == [1, 2, 3]);
assert([each [1, 2], 3] == [1, 2, 3]);

// let inside a comprehension.
assert([for (i = [1:3]) let(sq = i * i) sq + 1] == [2, 5, 10]);

// Nested for, and two variables in one for.
assert([for (i = [0:1]) for (j = [0:1]) [i, j]] == [[0, 0], [0, 1], [1, 0], [1, 1]]);
assert([for (i = [0:1], j = [0:1]) i * 2 + j] == [0, 1, 2, 3]);

// The C-style for: init; condition; update.
assert([for (i = 0; i < 4; i = i + 1) i] == [0, 1, 2, 3]);

cube(1);
