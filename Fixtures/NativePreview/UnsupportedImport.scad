// A supported cube beside an imported mesh, which the native preview
// doesn't do. The mesh is a hand-written tetrahedron beside this file.

cube(2);

translate([5, 0, 0])
    import("UnsupportedImportShape.stl");
