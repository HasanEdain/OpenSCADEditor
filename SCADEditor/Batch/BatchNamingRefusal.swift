import Foundation

/// Why a batch is refused before anything renders (`ENGINEERING_LOCAL.md`,
/// batch naming). Each message is `Tools/scad-batch`'s, word for word, so the
/// app and the script say the same thing.
nonisolated enum BatchNamingRefusal: Error, Equatable, Sendable {
    /// A name holds a NUL, which no argument can carry to OpenSCAD.
    case nulInName
    case noSets
    /// The set file has sets, but none is chosen to export (the app's own: the script takes every set).
    case noSetChosen
    /// No format is chosen (the app's own: the script defaults to STL).
    case noFormats
    /// Two formats write one extension (`stl` and `binstl`), or one is given twice.
    case formatsShareExtension(BatchFormat, BatchFormat)
    /// The set file names a set twice: OpenSCAD reads the first, others the last.
    case repeatedSet(String)
    case emptyName
    /// The file would start with `.`, hidden in Finder.
    case hiddenFile(set: String)
    /// The file name, extension included, is over the most bytes a name takes.
    case tooLong(set: String, bytes: Int)
    /// Two sets would write one file on the default, case-insensitive volume.
    case collision(first: String, second: String, file: String)

    var message: String {
        switch self {
        case .nulInName:
            "a set's name holds a NUL character, which can't be passed to OpenSCAD"
        case .noSets:
            "the set file has no parameter sets"
        case .noSetChosen:
            "no set is chosen"
        case .noFormats:
            "no format is chosen"
        case let .formatsShareExtension(first, second):
            "formats \(first.rawValue) and \(second.rawValue) both write .\(first.fileExtension) files"
        case .repeatedSet(let name):
            "the set file repeats the set '\(name)': OpenSCAD and the editor would read it differently"
        case .emptyName:
            "a set has an empty name"
        case .hiddenFile(let name):
            "the set '\(name)' would make a hidden file, starting with '.'"
        case let .tooLong(name, bytes):
            "the set '\(name)' makes a file name of \(bytes) bytes; the most is \(BatchNaming.nameMaxBytes)"
        case let .collision(first, second, file):
            "the sets '\(first)' and '\(second)' would both write '\(file)'"
        }
    }
}
