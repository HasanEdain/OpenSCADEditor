import Foundation

/// A definition of a name: an assignment, a parameter, a loop or `let`
/// variable, or a function or module. Identified by the range of its name.
nonisolated struct Binding: Hashable, Sendable {

    enum Kind: Hashable, Sendable {
        case assignment, parameter, loopVariable, letVariable, function, module
    }

    let name: String
    let namespace: Namespace
    let kind: Kind
    /// The name's token: the binding's identity.
    let nameRange: SourceRange
}
