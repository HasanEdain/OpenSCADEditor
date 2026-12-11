import Foundation

/// The rows onboarding shows, one per permission SCADEditor may ask for.
/// A raw value is stored in the "seen" list, so it never changes; a release
/// adding a permission adds a case, and the window shows again.
nonisolated enum PermissionRow: String, CaseIterable, Sendable {
    case openSCAD = "openscad"
    case folders = "folders"
    case openSCADLibrary = "openscad-library"
    case openSCADFeatures = "openscad-features"

    /// How "new since you last looked" names it.
    var title: String {
        switch self {
        case .openSCAD: "OpenSCAD itself"
        case .folders: "the folders SCADEditor can read"
        case .openSCADLibrary: "OpenSCAD’s library folder"
        case .openSCADFeatures: "OpenSCAD’s experimental features"
        }
    }
}
