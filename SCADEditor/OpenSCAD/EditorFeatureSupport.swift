import Foundation

/// Which of OpenSCAD's experimental features the editor's own evaluation
/// follows, so its warnings match a render that enables them. Each
/// `feature-<name>` leaf adds its name; until then Settings marks the
/// feature as not yet checked by the editor.
nonisolated enum EditorFeatureSupport {

    static let followed: Set<String> = ["import-function", "object-function"]

    static func follows(_ feature: String) -> Bool {
        followed.contains(feature)
    }
}
