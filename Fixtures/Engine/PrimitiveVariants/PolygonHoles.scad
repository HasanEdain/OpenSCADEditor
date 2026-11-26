// polygon with paths: an outline and one hole, extruded.

linear_extrude(1)
    polygon(
        points = [[0, 0], [6, 0], [6, 6], [0, 6], [2, 2], [4, 2], [4, 4], [2, 4]],
        paths = [[0, 1, 2, 3], [4, 5, 6, 7]]
    );
