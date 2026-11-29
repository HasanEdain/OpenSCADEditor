import Foundation

/// Why a rename can't be made, said in the rename field.
nonisolated enum RenameRefusal: Error, Equatable, Sendable {
    /// The new name isn't a name: empty, a keyword, starting with a digit, or not one token.
    case notAName(String)
    /// The new name is the old one.
    case sameName
    /// A `$` variable is set by whoever calls; its uses can't all be found here.
    case dollarVariable(String)
    /// OpenSCAD has one of that name, which the renamed one would hide.
    case hidesBuiltin(String)
    /// A file this one uses or includes defines that name.
    case definedElsewhere(name: String, file: String)
    /// A use in another file reaches the renamed one.
    case usedElsewhere(file: String)
    /// After the rename a use would mean something else: the use's line, and its name.
    case changesMeaning(name: String, line: Int)
    /// Another definition of that name is in the same place, and would merge with it or replace it.
    case alreadyDefined(name: String, line: Int)
    /// Renaming apart needs an assignment that overwrites an earlier one in its scope.
    case notAnOverwrite

    var message: String {
        switch self {
        case .notAName(let name): "`\(name)` isn't a name OpenSCAD accepts"
        case .sameName: "That is its name already"
        case .dollarVariable(let name): "`\(name)` is set by whoever calls; its uses can't all be found here"
        case .hidesBuiltin(let name): "`\(name)` is OpenSCAD's own; a definition of that name would hide it"
        case .definedElsewhere(let name, let file): "`\(name)` is defined in \(file) too"
        case .usedElsewhere(let file): "It is used in \(file); renaming across files comes later"
        case .changesMeaning(let name, let line): "`\(name)` on line \(line) would mean something else"
        case .alreadyDefined(let name, let line): "`\(name)` is already defined here, on line \(line)"
        case .notAnOverwrite: "Only an assignment that overwrites an earlier one can be renamed apart"
        }
    }
}
