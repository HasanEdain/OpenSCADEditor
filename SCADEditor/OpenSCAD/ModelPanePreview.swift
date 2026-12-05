import MeshViewKit

/// A mesh for `ModelPane`'s previews: a 20 × 10 × 6 box.
enum ModelPanePreview {

    static let box: MeshV1 = {
        let corner = (0 ..< 8).map { i in SIMD3<Double>(i & 1 == 0 ? 0 : 20, i & 2 == 0 ? 0 : 10, i & 4 == 0 ? 0 : 6) }
        // Each face as two triangles, counter-clockwise seen from outside.
        let faces = [(0, 2, 3, 1), (4, 5, 7, 6), (0, 1, 5, 4), (2, 6, 7, 3), (0, 4, 6, 2), (1, 3, 7, 5)]
        return MeshV1(triangles: faces.flatMap { a, b, c, d in
            [TriangleV1(corner[a], corner[b], corner[c]), TriangleV1(corner[a], corner[c], corner[d])]
        })
    }()
}
