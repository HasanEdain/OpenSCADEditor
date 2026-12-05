import AppKit
import MeshViewKit
import SwiftUI
import os

/// What the model view draws around the model, as chosen in Settings: the
/// axes with their ruler, and the grid, each shown or hidden and in its own
/// color; both shown, in white, until changed. Saved in the app's
/// key-value storage as versioned JSON (`{"schemaVersion": 1, …}`), through
/// `RawRepresentable` so `@AppStorage` keeps it; saved text it can't read
/// is logged and the defaults are used.
nonisolated struct ModelAxesPreferences: Equatable, Sendable {

    static let storageKey = "model.axes.v1"
    static let schemaVersion = 1

    static let logger = Logger(subsystem: "com.npcdevelopment.scadeditor", category: "settings")

    var showsAxes = true
    var axesColor = SRGBColor.white
    var showsGrid = true
    var gridColor = SRGBColor.white

    init() {}

    /// Whether everything is as it starts, so Restore Defaults has nothing to do.
    var isDefault: Bool { self == ModelAxesPreferences() }

    /// By the choices, never by `rawValue`: the standard library's `==` for
    /// a `RawRepresentable` type would otherwise compare the saved text.
    static func == (lhs: ModelAxesPreferences, rhs: ModelAxesPreferences) -> Bool {
        (lhs.showsAxes, lhs.axesColor, lhs.showsGrid, lhs.gridColor) == (rhs.showsAxes, rhs.axesColor, rhs.showsGrid, rhs.gridColor)
    }

    /// The choices as MeshViewKit takes them.
    var style: AxesStyleV1 {
        AxesStyleV1(showsAxes: showsAxes, axesColor: Color(nsColor: axesColor.nsColor),
                    showsGrid: showsGrid, gridColor: Color(nsColor: gridColor.nsColor))
    }

    /// The saved form. Its own type, since `ModelAxesPreferences` is
    /// `RawRepresentable` and Codable would encode it through `rawValue`.
    private struct Stored: Codable {
        let schemaVersion: Int
        let showsAxes: Bool
        let axesColor: SRGBColor
        let showsGrid: Bool
        let gridColor: SRGBColor
    }
}

extension ModelAxesPreferences: RawRepresentable {

    init?(rawValue: String) {
        let stored: Stored
        do {
            stored = try JSONDecoder().decode(Stored.self, from: Data(rawValue.utf8))
        } catch {
            Self.logger.error("couldn't read the saved model axes (\(error.localizedDescription, privacy: .public)); using the defaults")
            return nil
        }
        guard stored.schemaVersion == Self.schemaVersion else {
            Self.logger.error("the saved model axes are schema version \(stored.schemaVersion), not \(Self.schemaVersion); using the defaults")
            return nil
        }
        showsAxes = stored.showsAxes
        axesColor = stored.axesColor
        showsGrid = stored.showsGrid
        gridColor = stored.gridColor
    }

    /// With sorted keys, so the same choices always save the same text.
    var rawValue: String {
        do {
            let encoder = JSONEncoder()
            encoder.outputFormatting = .sortedKeys
            let stored = Stored(schemaVersion: Self.schemaVersion, showsAxes: showsAxes, axesColor: axesColor,
                                showsGrid: showsGrid, gridColor: gridColor)
            return String(decoding: try encoder.encode(stored), as: UTF8.self)
        } catch {
            Self.logger.error("couldn't save the model axes (\(error.localizedDescription, privacy: .public))")
            return ""
        }
    }
}
