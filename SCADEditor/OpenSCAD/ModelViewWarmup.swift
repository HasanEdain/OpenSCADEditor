import MeshViewKit
import SwiftUI

/// An invisible, one-point model view a window holds until its first model
/// is shown, so RealityKit has started (and built its materials) before the
/// first render needs it: creating the first model view cost ~0.4 s of the
/// first render's time to screen (`render-timing`). It draws a single
/// triangle, in the same view, materials and axes as the real one.
struct ModelViewWarmup: View {

    /// One triangle: enough for the model's material and the axes' to be built.
    static let mesh = MeshV1(triangles: [TriangleV1(.zero, SIMD3(1, 0, 0), SIMD3(0, 1, 0))])
    /// Its side, in points: the smallest a view still lays out and draws.
    private static let side: CGFloat = 1

    var body: some View {
        MeshViewV1(mesh: Self.mesh)
            .frame(width: Self.side, height: Self.side)
            .opacity(0)
            .allowsHitTesting(false)
            .accessibilityHidden(true)
    }
}

#Preview {
    ModelViewWarmup()
        .padding()
}
