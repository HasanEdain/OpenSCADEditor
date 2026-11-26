// A closed polyhedron with quad faces: a box whose corner [4, 4, 5] is
// raised, so its top face is not planar. Each face lists its points
// clockwise, seen from outside.

polyhedron(
    points = [
        [0, 0, 0], [4, 0, 0], [4, 4, 0], [0, 4, 0],
        [0, 0, 4], [4, 0, 4], [4, 4, 5], [0, 4, 4]
    ],
    faces = [
        [0, 1, 2, 3],  // bottom
        [4, 7, 6, 5],  // top, not planar
        [0, 4, 5, 1],  // front, y = 0
        [1, 5, 6, 2],  // right, x = 4
        [2, 6, 7, 3],  // back, y = 4
        [3, 7, 4, 0]   // left, x = 0
    ]
);
