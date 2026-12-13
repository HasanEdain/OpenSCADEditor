@testable import SCADEditor

/// Keeps the launch a stand-in for OpenSCAD was given.
actor LaunchRecorder {
    private(set) var launch: RenderJob.Launch?
    func record(_ launch: RenderJob.Launch) { self.launch = launch }
}
