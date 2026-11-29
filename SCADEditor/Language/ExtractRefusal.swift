import Foundation

/// Why a selection can't be extracted, said in the extract popover.
nonisolated enum ExtractRefusal: Error, Equatable, Sendable {
    /// The selection isn't whole statements or one whole expression.
    case notWhole
    /// It holds a module or function definition, whose visibility would move.
    case containsDefinition
    /// It uses `children()` or `$children`, which mean the enclosing module's children.
    case usesChildren
    /// Several children of a call that treats its children apart (`difference`), which would become one.
    case separatesChildren(String)
    /// It assigns a variable used, or assigned again, outside it: a module can't hand a value back.
    case assignsUsedLater(name: String, line: Int)
    /// It uses a module or function defined in an inner scope, which the top level can't see.
    case usesLocalDefinition(String)
    /// The new name isn't a name OpenSCAD accepts.
    case notAName(String)
    /// OpenSCAD has a module or function of that name, which the new one would hide.
    case hidesBuiltin(String)
    /// A definition of that name is already there.
    case alreadyDefined(name: String, line: Int)
    /// After extracting, a use would mean something else.
    case changesMeaning(name: String, line: Int)

    var message: String {
        switch self {
        case .notWhole: "Select whole statements, or one whole expression"
        case .containsDefinition: "The selection defines a module or function; move it on its own"
        case .usesChildren: "The selection uses children(), which means the enclosing module's children"
        case .separatesChildren(let name):
            "`\(name)()` treats its children apart; extracted together they would become one child"
        case .assignsUsedLater(let name, let line): "`\(name)` is assigned here and used on line \(line); a module can't return it"
        case .usesLocalDefinition(let name): "`\(name)` is defined inside a module, out of reach of the top level"
        case .notAName(let name): "`\(name)` isn't a name OpenSCAD accepts"
        case .hidesBuiltin(let name): "`\(name)` is OpenSCAD's own; a definition of that name would hide it"
        case .alreadyDefined(let name, let line): "`\(name)` is already defined, on line \(line)"
        case .changesMeaning(let name, let line): "`\(name)` on line \(line) would mean something else"
        }
    }
}
