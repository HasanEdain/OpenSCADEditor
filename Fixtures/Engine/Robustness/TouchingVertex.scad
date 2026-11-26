// expect: WARNING (no line) CGAL: two solids meeting at a vertex aren't a valid 2-manifold

// Two cubes sharing only a vertex, unioned.

union() {
    cube(2);
    translate([2, 2, 2]) cube(2);
}
