// polygon with an outline, a hole, and an island inside the hole, extruded.

linear_extrude(1)
    polygon(
        points = [
            [0, 0], [10, 0], [10, 10], [0, 10],
            [2, 2], [8, 2], [8, 8], [2, 8],
            [4, 4], [6, 4], [6, 6], [4, 6]
        ],
        paths = [[0, 1, 2, 3], [4, 5, 6, 7], [8, 9, 10, 11]]
    );
