import Foundation

/// The OpenSCAD version an install reports, and the one this release needs.
nonisolated enum OpenSCADVersion {

    /// The only version the first release supports (`ENGINEERING_LOCAL.md`).
    static let required = "2026.10.31"

    /// The `yyyy.mm.dd` version in OpenSCAD's `--version` output, which it
    /// prints as `OpenSCAD version 2026.10.31` (on stderr). Build suffixes
    /// after the date are ignored. `nil` if no version line is found.
    static func parse(_ output: String) -> String? {
        guard let match = output.firstMatch(of: /OpenSCAD version (\d{4}\.\d{2}\.\d{2})/) else {
            return nil
        }
        return String(match.output.1)
    }

    /// Whether `output` reports exactly the required version.
    static func isSupported(_ output: String) -> Bool {
        parse(output) == required
    }
}
