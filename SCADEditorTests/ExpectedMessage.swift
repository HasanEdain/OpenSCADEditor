import Foundation

/// A message a fixture marks as expected: `// expect: KIND` on a line, or
/// `// expect: KIND (no line)` for a message OpenSCAD gives no line.
struct ExpectedMessage: Hashable, CustomStringConvertible {

    enum Kind: String, CaseIterable {
        case error = "ERROR", warning = "WARNING", deprecated = "DEPRECATED"
    }

    let kind: Kind
    /// The marked line, from 1; `nil` for a message with no line.
    let line: Int?

    var description: String { "\(kind.rawValue) \(line.map(String.init) ?? "?")" }

    /// The markers in `text`, in line order. Matches `golden.sh`'s reading.
    static func markers(in text: String) -> [ExpectedMessage] {
        let lines = text.split(separator: "\n", omittingEmptySubsequences: false)
        return lines.enumerated().compactMap { index, line in
            guard let match = line.firstMatch(of: /\/\/ *expect: *(ERROR|WARNING|DEPRECATED)( *\(no line\))?/),
                  let kind = Kind(rawValue: String(match.output.1)) else { return nil }
            return ExpectedMessage(kind: kind, line: match.output.2 == nil ? index + 1 : nil)
        }
    }
}
