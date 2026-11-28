import Foundation
@testable import SCADEditor

/// A fixture's `.log` from `golden.sh`: OpenSCAD's output from each run,
/// each under a `== <run>` heading.
struct GoldenLog {

    /// The run that evaluates the file without rendering its geometry.
    static let evaluationRun = "csg"

    let text: String

    /// What each `echo` printed in the evaluation run, in order, without
    /// OpenSCAD's `ECHO: ` prefix.
    var echoes: [String] {
        var inRun = false
        var echoes: [String] = []
        for line in text.split(separator: "\n", omittingEmptySubsequences: false) {
            if line.hasPrefix("== ") {
                inRun = line.dropFirst(3) == Self.evaluationRun
            } else if inRun, line.hasPrefix(Echo.prefix) {
                echoes.append(String(line.dropFirst(Echo.prefix.count)))
            }
        }
        return echoes
    }
}
