import Foundation

/// Whether the OpenSCAD the user chose can render, and if not, why: what
/// Render's sheet and Settings say about it.
nonisolated enum OpenSCADStatus: Equatable, Sendable {
    /// None chosen yet.
    case notChosen
    /// The required version, ready to run.
    case ready(version: String)
    /// The chosen app holds no OpenSCAD command-line tool.
    case notOpenSCAD
    /// macOS blocks the downloaded app until it is opened once from the Finder.
    case quarantined
    /// Another version, or one whose version couldn't be read (`nil`).
    case wrongVersion(found: String?)
    /// It couldn't be launched, or failed reporting its version.
    case wontRun

    /// Where to download the version this release supports.
    static let downloadPage = "https://openscad.org/downloads.html"

    var isReady: Bool {
        if case .ready = self { return true }
        return false
    }

    /// What the sheet and Settings say.
    var message: String {
        let required = OpenSCADVersion.required
        return switch self {
        case .notChosen:
            "Rendering uses OpenSCAD \(required), installed separately. Choose where it is installed, or download it."
        case .ready(let version):
            "OpenSCAD \(version) is ready."
        case .notOpenSCAD:
            "That app isn't OpenSCAD. Choose OpenSCAD \(required), or download it."
        case .quarantined:
            "macOS is blocking OpenSCAD because it was downloaded. Open it once from the Finder and confirm, then try again."
        case .wrongVersion(let found?):
            "This is OpenSCAD \(found); SCADEditor needs OpenSCAD \(required). Choose that version, or download it."
        case .wrongVersion(nil):
            "SCADEditor couldn't tell which version of OpenSCAD this is; it needs OpenSCAD \(required)."
        case .wontRun:
            "OpenSCAD didn't run. Choose OpenSCAD \(required) again, or download it."
        }
    }
}
