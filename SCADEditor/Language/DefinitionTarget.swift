import Foundation

/// Where a use of a name leads, by scope resolution: to a definition in
/// the document, or to a note saying where it comes from.
nonisolated enum DefinitionTarget: Equatable, Sendable {
    /// Defined in the document: its name.
    case here(SourceRange)
    /// Defined in a file the document uses or includes.
    case elsewhere(name: String, kind: Binding.Kind, file: String, line: Int)
    /// One of OpenSCAD's own.
    case builtin(name: String, namespace: Namespace)
    /// A `$` variable a module's callers set.
    case dynamic(name: String)
    /// Defined nowhere the editor can see.
    case undefined(name: String)

    /// What the note at the name says, for all but `here`.
    var note: String? {
        switch self {
        case .here: nil
        case .elsewhere(let name, let kind, let file, let line): "\(name): \(Self.word(for: kind)) in \(file), line \(line)"
        case .builtin(let name, let namespace): "\(name): built-in \(Self.word(for: namespace))"
        case .dynamic(let name): "\(name): set by whoever calls this module"
        case .undefined(let name): "\(name): not defined here"
        }
    }

    private static func word(for kind: Binding.Kind) -> String {
        switch kind {
        case .module: "module"
        case .function: "function"
        case .parameter: "parameter"
        case .assignment, .loopVariable, .letVariable: "variable"
        }
    }

    private static func word(for namespace: Namespace) -> String {
        switch namespace {
        case .module: "module"
        case .function: "function"
        case .variable: "variable"
        }
    }
}
