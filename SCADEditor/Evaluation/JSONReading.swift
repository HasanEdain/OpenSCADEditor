import Foundation

/// Whose reading of JSON `JSONValueReader` follows, each measured against
/// OpenSCAD 2026.10.31: they share the grammar and differ only where its two
/// readers do.
nonisolated enum JSONReading: Sendable {
    /// `import()` (nlohmann's reader): the first value, anything after it
    /// ignored; a number beyond a double fails.
    case importFunction
    /// A parameter-set file for `-p` (Boost's property tree): the value
    /// alone, nothing after it; a number beyond a double is read (as
    /// infinity), since OpenSCAD keeps the file and that value goes unused.
    case parameterSetFile

    var readsAlone: Bool { self == .parameterSetFile }
    var refusesOverflow: Bool { self == .importFunction }
}
