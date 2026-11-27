import Observation

/// The editor style in use, shared through the environment: replacing it
/// restyles every open editor at once. In memory for now; a later leaf
/// keeps it in the app's settings.
@Observable
final class EditorAppearance {
    var style: EditorStyle

    init(style: EditorStyle = .standard) {
        self.style = style
    }
}
