import Foundation
import os

/// The colors the user chose in Settings in place of the standard theme's,
/// each for one slot in one appearance; what isn't overridden stays
/// standard. Saved in the app's key-value storage as versioned JSON
/// (`{"schemaVersion": 1, "colors": […]}`), through `RawRepresentable` so
/// `@AppStorage` keeps it; saved text it can't read is logged and the
/// standard theme is used.
nonisolated struct ThemeOverrides: Equatable, Sendable {

    static let storageKey = "editor.theme.overrides.v1"
    static let schemaVersion = 1

    private static let logger = Logger(subsystem: "com.npcdevelopment.scadeditor", category: "settings")

    private var colors: [Key: SRGBColor] = [:]

    init() {}

    var isEmpty: Bool { colors.isEmpty }

    /// By the colors, never by `rawValue`: the standard library's `==` for
    /// a `RawRepresentable` type would otherwise compare the saved text.
    static func == (lhs: ThemeOverrides, rhs: ThemeOverrides) -> Bool { lhs.colors == rhs.colors }

    /// The chosen color for `slot` in `appearance`; setting `nil` restores
    /// the standard one.
    subscript(slot: ColorSlot, appearance: ThemeAppearance) -> SRGBColor? {
        get { colors[Key(slot: slot, appearance: appearance)] }
        set { colors[Key(slot: slot, appearance: appearance)] = newValue }
    }

    private struct Key: Hashable, Sendable {
        let slot: ColorSlot
        let appearance: ThemeAppearance
    }

    /// The saved form. Its own type, since `ThemeOverrides` is
    /// `RawRepresentable` and Codable would encode it through `rawValue`.
    private struct Stored: Codable {
        let schemaVersion: Int
        let colors: [Entry]
    }

    private struct Entry: Codable {
        let slot: ColorSlot
        let appearance: ThemeAppearance
        let color: SRGBColor
    }
}

extension ThemeOverrides: RawRepresentable {

    init?(rawValue: String) {
        let stored: Stored
        do {
            stored = try JSONDecoder().decode(Stored.self, from: Data(rawValue.utf8))
        } catch {
            Self.logger.error("couldn't read the saved theme colors (\(error.localizedDescription, privacy: .public)); using the standard theme")
            return nil
        }
        guard stored.schemaVersion == Self.schemaVersion else {
            Self.logger.error("the saved theme colors are schema version \(stored.schemaVersion), not \(Self.schemaVersion); using the standard theme")
            return nil
        }
        for entry in stored.colors {
            self[entry.slot, entry.appearance] = entry.color
        }
    }

    /// Ordered by slot, then appearance, with sorted keys, so the same
    /// colors always save the same text.
    var rawValue: String {
        let entries = ColorSlot.allCases.flatMap { slot in
            ThemeAppearance.allCases.compactMap { appearance in
                self[slot, appearance].map { Entry(slot: slot, appearance: appearance, color: $0) }
            }
        }
        do {
            let encoder = JSONEncoder()
            encoder.outputFormatting = .sortedKeys
            let data = try encoder.encode(Stored(schemaVersion: Self.schemaVersion, colors: entries))
            return String(decoding: data, as: UTF8.self)
        } catch {
            Self.logger.error("couldn't save the theme colors (\(error.localizedDescription, privacy: .public))")
            return ""
        }
    }
}
