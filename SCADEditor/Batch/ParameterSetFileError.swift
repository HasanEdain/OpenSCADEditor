import Foundation

/// Why a file can't be read as a parameter-set file. OpenSCAD reads a file
/// it can't parse as no sets at all, and renders the defaults without
/// failing (`Spikes/BatchCLI.md`), so the batch refuses it instead.
nonisolated enum ParameterSetFileError: Error, Equatable, Sendable {
    /// Not JSON as OpenSCAD's `-p` reads it, with the reader's reason.
    case notJSON(String)
    /// JSON, but not an object with a `parameterSets` object of objects.
    case notSetFile
    /// `parameterSets` given twice: OpenSCAD reads the first, others the last.
    case repeatedParameterSets

    var message: String {
        switch self {
        case .notJSON(let reason):
            "the set file isn't JSON as OpenSCAD reads it: \(reason)"
        case .notSetFile:
            "the set file isn't a parameter-set file: JSON with a \"parameterSets\" object of sets"
        case .repeatedParameterSets:
            "the set file holds \"parameterSets\" twice: OpenSCAD and the editor would read it differently"
        }
    }
}
