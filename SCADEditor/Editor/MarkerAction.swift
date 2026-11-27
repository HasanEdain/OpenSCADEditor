import Foundation

/// A button a line marker offers, such as **Grant access…**: its title and
/// what pressing it does.
struct MarkerAction {
    let title: String
    let perform: () -> Void
}
