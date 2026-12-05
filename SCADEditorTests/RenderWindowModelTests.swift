import Foundation
import MeshViewKit
import Testing
@testable import SCADEditor

/// What the shared Render window shows: the last render of any file, a
/// failed or empty one with no model, and nothing new for a stopped one.
@Suite("Render window — the last render of any file")
struct RenderWindowModelTests {

    private static let mesh = MeshV1(triangles: [TriangleV1(.zero, SIMD3(1, 0, 0), SIMD3(0, 1, 0))])
    private static let other = MeshV1(triangles: [TriangleV1(.zero, SIMD3(2, 0, 0), SIMD3(0, 2, 0))])
    private static let time = Duration.milliseconds(100)

    @Test func nothingIsShownBeforeARender() {
        let model = RenderWindowModel()
        #expect(model.shown == nil)
        #expect(model.windowTitle == "Render")
    }

    @Test func aRenderIsShownUnderItsFilesName() {
        let model = RenderWindowModel()
        #expect(model.show(.rendered(mesh: Self.mesh, duration: Self.time), fileName: "Box.scad"))
        #expect(model.shown?.mesh == Self.mesh)
        #expect(model.windowTitle == "Render — Box.scad")
    }

    @Test func anotherFilesRenderReplacesIt() {
        let model = RenderWindowModel()
        model.show(.rendered(mesh: Self.mesh, duration: Self.time), fileName: "A.scad")
        model.show(.rendered(mesh: Self.other, duration: Self.time), fileName: "B.scad")
        #expect(model.shown?.mesh == Self.other)
        #expect(model.shown?.fileName == "B.scad")
    }

    @Test(arguments: [RenderOutcome.failed(reason: "ERROR"), .empty(duration: time)])
    func aRenderWithNoModelShowsNoModel(_ outcome: RenderOutcome) {
        let model = RenderWindowModel()
        model.show(.rendered(mesh: Self.mesh, duration: Self.time), fileName: "A.scad")
        #expect(model.show(outcome, fileName: "A.scad"))
        #expect(model.shown?.mesh == nil)
        #expect(model.shown?.outcome == outcome)
    }

    @Test func aStoppedRenderChangesNothing() {
        let model = RenderWindowModel()
        model.show(.rendered(mesh: Self.mesh, duration: Self.time), fileName: "A.scad")
        #expect(!model.show(.stopped, fileName: "B.scad"))
        #expect(model.shown?.mesh == Self.mesh)
        #expect(model.shown?.fileName == "A.scad")
    }

    @Test func aStoppedRenderIsNothingToShow() {
        #expect(RenderWindowModel.Shown(fileName: "A.scad", outcome: .stopped) == nil)
    }

    @Test func theDrawnMeshIsTimedInTheRendersOwnWindow() {
        let renders = RenderModel()
        let model = RenderWindowModel()
        renders.finish(.rendered(mesh: Self.mesh, duration: Self.time))
        model.show(renders.outcome ?? .stopped, fileName: "A.scad", from: renders)
        #expect(renders.shownAfter == nil)
        model.meshShown()
        #expect(renders.shownAfter != nil)
    }

    // MARK: Across launches

    @Test(arguments: [(ModelViewPlacement.window, true, true), (.window, false, false),
                      (.beside, true, false), (.below, true, false), (.beside, false, false)])
    func itOpensAtLaunchOnlyIfOpenAtQuitAndStillChosen(_ placement: ModelViewPlacement, _ wasOpen: Bool, _ opens: Bool) {
        #expect(RenderWindowModel.opensAtLaunch(placement: placement, wasOpen: wasOpen) == opens)
    }

    @Test func whetherItIsOpenIsKeptForTheNextLaunch() throws {
        let suite = "test.renderWindow.open"
        let defaults = try #require(UserDefaults(suiteName: suite))
        defer { defaults.removePersistentDomain(forName: suite) }
        let model = RenderWindowModel(defaults: defaults)
        #expect(!defaults.bool(forKey: RenderWindowModel.openKey))
        model.opened()
        #expect(model.isOpen && defaults.bool(forKey: RenderWindowModel.openKey))
        model.closed()
        #expect(!model.isOpen && !defaults.bool(forKey: RenderWindowModel.openKey))
    }

    @Test func itOpensForLaunchOnceWhenOpenAtQuitInWindowMode() throws {
        let suite = "test.renderWindow.launch"
        let defaults = try #require(UserDefaults(suiteName: suite))
        defer { defaults.removePersistentDomain(forName: suite) }
        defaults.set(ModelViewPlacement.window.rawValue, forKey: ModelViewPlacement.storageKey)
        defaults.set(true, forKey: RenderWindowModel.openKey)
        let model = RenderWindowModel(defaults: defaults)
        #expect(model.takeLaunchOpening())
        #expect(!model.takeLaunchOpening())
    }

    @Test func itDoesntOpenForLaunchWhenClosedAtQuit() throws {
        let suite = "test.renderWindow.launchClosed"
        let defaults = try #require(UserDefaults(suiteName: suite))
        defer { defaults.removePersistentDomain(forName: suite) }
        defaults.set(ModelViewPlacement.window.rawValue, forKey: ModelViewPlacement.storageKey)
        #expect(!RenderWindowModel(defaults: defaults).takeLaunchOpening())
    }

    @Test func closingAsTheAppQuitsKeepsItRecordedAsOpen() throws {
        let suite = "test.renderWindow.quit"
        let defaults = try #require(UserDefaults(suiteName: suite))
        defer { defaults.removePersistentDomain(forName: suite) }
        let model = RenderWindowModel(defaults: defaults)
        model.opened()
        model.quitting()
        model.closed()
        #expect(!model.isOpen)
        #expect(defaults.bool(forKey: RenderWindowModel.openKey))
    }
}
