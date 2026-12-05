import SwiftUI

/// Where a render shows, chosen in every editor window's toolbar: beside
/// the editor, below it, or in the one Render window every file shares. One choice for the whole app, kept in the app's
/// key-value storage under `storageKey` by its raw value, so the names are
/// stable: a renamed case would forget the user's choice.
nonisolated enum ModelViewPlacement: String, CaseIterable, Identifiable {

    case beside
    case below
    case window

    static let storageKey = "model.placement.v1"
    static let standard = ModelViewPlacement.beside

    var id: Self { self }

    var title: String {
        switch self {
        case .beside: "Beside the Editor"
        case .below: "Below the Editor"
        case .window: "In the Render Window"
        }
    }

    var systemImage: String {
        switch self {
        case .beside: "rectangle.split.2x1"
        case .below: "rectangle.split.1x2"
        case .window: "macwindow"
        }
    }

    /// The axis the editor and the model share; `nil` when the model shows
    /// in its own window, leaving the editor alone.
    var axis: Axis? {
        switch self {
        case .beside: .horizontal
        case .below: .vertical
        case .window: nil
        }
    }
}
