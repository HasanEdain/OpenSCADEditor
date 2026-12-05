import MeshViewKit
import Testing
@testable import SCADEditor

/// What the model view shows as renders end: the last mesh made, out of
/// date once a later render doesn't make one.
@Suite("Render — the mesh kept for the model view")
struct RenderModelTests {

    private static let first = MeshV1(triangles: [TriangleV1(.zero, SIMD3(1, 0, 0), SIMD3(0, 1, 0))])
    private static let second = MeshV1(triangles: [TriangleV1(.zero, SIMD3(2, 0, 0), SIMD3(0, 2, 0))])
    private static let time = Duration.milliseconds(100)

    @Test func noRenderYetShowsNoMesh() {
        let model = RenderModel()
        #expect(model.mesh == nil)
        #expect(!model.meshIsCurrent)
    }

    @Test func aRenderShowsItsMeshAndTheNextReplacesIt() {
        let model = RenderModel()
        model.finish(.rendered(mesh: Self.first, duration: Self.time))
        #expect(model.mesh == Self.first && model.meshIsCurrent)
        model.finish(.rendered(mesh: Self.second, duration: Self.time))
        #expect(model.mesh == Self.second && model.meshIsCurrent)
    }

    @Test(arguments: [RenderOutcome.failed(reason: "ERROR"), .empty(duration: time), .stopped])
    func aRenderWithNoMeshKeepsTheLastOneOutOfDate(_ outcome: RenderOutcome) {
        let model = RenderModel()
        model.finish(.rendered(mesh: Self.first, duration: Self.time))
        model.finish(outcome)
        #expect(model.mesh == Self.first)
        #expect(!model.meshIsCurrent)
    }

    @Test func stoppingMarksTheMeshOutOfDate() {
        let model = RenderModel()
        model.finish(.rendered(mesh: Self.first, duration: Self.time))
        model.stop()
        #expect(model.mesh == Self.first && !model.meshIsCurrent)
    }

    @Test func aFailureBeforeAnyMeshShowsNone() {
        let model = RenderModel()
        model.finish(.failed(reason: "ERROR"))
        #expect(model.mesh == nil)
    }
}
