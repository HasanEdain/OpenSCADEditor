import Foundation

/// What completing a built-in module or function inserts after its name:
/// the leading arguments, by position, each a placeholder to fill in.
nonisolated struct BuiltinSignature: Sendable {

    /// One leading argument.
    enum Slot: Sendable, Equatable {
        /// A parameter, its name the placeholder.
        case parameter(String)
        /// A vector given to `parameter`, each component a placeholder: `[x, y, z]`.
        case vector(parameter: String, components: [String])

        /// The parameter it fills.
        var parameter: String {
            switch self {
            case .parameter(let name), .vector(let name, _): name
            }
        }

        /// Its placeholders, in order.
        var placeholders: [String] {
            switch self {
            case .parameter(let name): [name]
            case .vector(_, let components): components
            }
        }
    }

    let slots: [Slot]

    init(_ slots: [Slot] = []) {
        self.slots = slots
    }

    /// Plain parameters, by name.
    static func parameters(_ names: String...) -> BuiltinSignature {
        BuiltinSignature(names.map(Slot.parameter))
    }

    /// One vector, the first argument.
    static func vector(_ parameter: String, _ components: String...) -> BuiltinSignature {
        BuiltinSignature([.vector(parameter: parameter, components: components)])
    }
}
