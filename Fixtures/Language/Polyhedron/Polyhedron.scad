// One polyhedron with explicit points and faces: a tetrahedron.
// Each face lists its points clockwise, seen from outside.

polyhedron(
    points = [[0, 0, 0], [10, 0, 0], [0, 10, 0], [0, 0, 10]],
    faces = [[0, 1, 2], [0, 2, 3], [0, 3, 1], [1, 3, 2]]
);
