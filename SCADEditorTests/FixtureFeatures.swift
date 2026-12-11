import Foundation

/// The experimental features a fixture is for, named in a comment anywhere
/// in it: `// features: import-function` (several separated by commas).
/// Its expected results come from OpenSCAD with them enabled. Matches
/// `golden.sh`'s reading.
enum FixtureFeatures {

    /// The features `text` names, in order, each once.
    static func named(in text: String) -> [String] {
        var names: [String] = []
        for line in text.split(separator: "\n", omittingEmptySubsequences: false) {
            guard let match = line.firstMatch(of: /\/\/ *features: *(.*)/) else { continue }
            for name in match.output.1.split(separator: ",") {
                let trimmed = name.filter { !$0.isWhitespace }
                if !trimmed.isEmpty, !names.contains(trimmed) { names.append(trimmed) }
            }
        }
        return names
    }

    /// OpenSCAD's flags enabling the features `text` names.
    static func flags(for text: String) -> [String] {
        named(in: text).map { "--enable=\($0)" }
    }
}
