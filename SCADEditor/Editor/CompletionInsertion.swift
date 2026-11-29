import Foundation

/// What accepting a completion inserts: the name, and for a module or
/// function its leading arguments as placeholders (`BuiltinSignatures` for
/// a built-in, every parameter for one of yours), `cube([x, y, z])`. The
/// placeholders' ranges are UTF-16, from the insertion's start.
nonisolated struct CompletionInsertion: Equatable, Sendable {

    let text: String
    let placeholders: [NSRange]

    /// The insertion for `item`; just the name for a variable, or when a
    /// `(` already follows (`callFollows`): the call is written.
    static func make(for item: CompletionItem, resolution: ScopeResolution?, callFollows: Bool) -> CompletionInsertion {
        guard item.namespace != .variable, !callFollows, let slots = slots(of: item, resolution: resolution) else {
            return CompletionInsertion(text: item.name, placeholders: [])
        }
        var text = item.name + "("
        var placeholders: [NSRange] = []
        func add(_ placeholder: String) {
            placeholders.append(NSRange(location: (text as NSString).length, length: (placeholder as NSString).length))
            text += placeholder
        }
        for (index, slot) in slots.enumerated() {
            if index > 0 { text += Self.separator }
            if case .vector(_, let components) = slot {
                text += "["
                for (part, component) in components.enumerated() {
                    if part > 0 { text += Self.separator }
                    add(component)
                }
                text += "]"
            } else {
                add(slot.parameter)
            }
        }
        return CompletionInsertion(text: text + ")", placeholders: placeholders)
    }

    private static let separator = ", "

    /// A built-in's slots, or a definition's parameters; `nil` when they can't be found.
    private static func slots(of item: CompletionItem, resolution: ScopeResolution?) -> [BuiltinSignature.Slot]? {
        if item.isBuiltin {
            let table = item.namespace == .module ? BuiltinSignatures.modules : BuiltinSignatures.functions
            return table[item.name]?.slots
        }
        guard let definition = item.definition, let names = resolution?.parameterNames(of: definition) else { return nil }
        return names.map(BuiltinSignature.Slot.parameter)
    }
}
