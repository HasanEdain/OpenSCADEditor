// Two cubes sharing only an edge, unioned: the result is not a manifold
// solid along that edge.

union() {
    cube(2);
    translate([2, 2, 0]) cube(2);
}
