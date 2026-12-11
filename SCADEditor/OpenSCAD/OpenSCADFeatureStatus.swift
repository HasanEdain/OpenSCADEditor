import Foundation

/// Whether SCADEditor knows which experimental features OpenSCAD's
/// preferences turn on: what Settings says, and later the status line.
nonisolated enum OpenSCADFeatureStatus: Equatable, Sendable {
    /// No grant to read OpenSCAD's preferences file.
    case notGranted
    /// Granted, but the file couldn't be read; the reason, for the user.
    case unreadable(reason: String)
    /// Read as SCADEditor launched (or when the grant was given).
    case read(OpenSCADFeatures)

    var isRead: Bool {
        if case .read = self { return true }
        return false
    }

    /// The features renders use: none unless the file was read.
    var enabled: [String] {
        if case .read(let features) = self { return features.enabled }
        return []
    }

    /// The enabled features the editor's own analysis follows
    /// (`EditorFeatureSupport`); for the rest it evaluates as stock
    /// OpenSCAD does.
    var followed: Set<String> {
        Set(enabled).intersection(EditorFeatureSupport.followed)
    }

    /// What Settings says.
    var message: String {
        switch self {
        case .notGranted:
            "Renders use none of OpenSCAD’s experimental features until SCADEditor may read OpenSCAD’s preferences."
        case .unreadable(let reason):
            "OpenSCAD’s preferences couldn’t be read (\(reason)), so renders use none of its experimental features."
        case .read(let features) where features.enabled.isEmpty:
            "OpenSCAD’s preferences turn on no experimental features. A change there takes effect the next time SCADEditor opens."
        case .read:
            "Turned on in OpenSCAD’s Preferences › Features. A change there takes effect the next time SCADEditor opens."
        }
    }
}
