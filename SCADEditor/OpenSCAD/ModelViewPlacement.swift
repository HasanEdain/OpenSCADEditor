import SwiftUI

/// Where a render shows, chosen in every editor window's toolbar: beside
/// the editor or below it. One choice for the whole app, kept in the app's
/// key-value storage under `storageKey` by its raw value, so the names are
/// stable: a renamed case would forget the user's choice.
nonisolated enum ModelViewPlacement: String, CaseIterable, Identifiable {

    case beside
    case below

    static let storageKey = "model.placement.v1"
    static let standard = ModelViewPlacement.beside

    var id: Self { self }

    var title: String {
        switch self {
        case .beside: "Beside the Editor"
        case .below: "Below the Editor"
        }
    }

    var systemImage: String {
        switch self {
        case .beside: "rectangle.split.2x1"
        case .below: "rectangle.split.1x2"
        }
    }

    /// The axis the editor and the model share.
    var axis: Axis {
        switch self {
        case .beside: .horizontal
        case .below: .vertical
        }
    }
}
