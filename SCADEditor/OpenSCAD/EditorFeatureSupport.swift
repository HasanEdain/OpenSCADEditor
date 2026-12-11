import Foundation

/// Which of OpenSCAD's experimental features the editor's own evaluation
/// follows, so its warnings match a render that enables them. Each
/// `feature-<name>` leaf adds its name; until then Settings marks the
/// feature as not yet checked by the editor, unless it changes nothing the
/// editor shows.
nonisolated enum EditorFeatureSupport {

    static let followed: Set<String> = [
        "import-function", "object-function", "roof", Evaluator.swizzleFeature, ChildGrouping.lazyUnionFeature,
    ]

    /// Features that change nothing the editor evaluates or reports, found
    /// by running OpenSCAD 2026.10.31 with and without each
    /// (`Spikes/ExperimentalFeatures.md`): what they change reaches the
    /// model through OpenSCAD's own render, which enables them. A pin bump
    /// reruns that survey.
    static let noEffect: Set<String> = [
        "discretization-by-error", "predictible-output", "vertex-object-renderers-indexing",
        "input-driver-dbus", "ai-features",
    ]

    static func follows(_ feature: String) -> Bool {
        followed.contains(feature)
    }

    /// Whether Settings marks `feature`, enabled, as not yet checked by the
    /// editor: one the editor neither follows nor knows to have no effect.
    static func isMarked(_ feature: String) -> Bool {
        !follows(feature) && !noEffect.contains(feature)
    }
}
