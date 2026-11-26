// Ranges [a:b] and [a:step:b], read through a list comprehension.

assert([for (i = [0:3]) i] == [0, 1, 2, 3]);
assert([for (i = [0:2:6]) i] == [0, 2, 4, 6]);

// A step that doesn't reach the end stops before it.
assert([for (i = [0:2:5]) i] == [0, 2, 4]);

// A negative step counts down.
assert([for (i = [3:-1:0]) i] == [3, 2, 1, 0]);

cube(1);
