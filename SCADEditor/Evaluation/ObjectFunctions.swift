import Foundation

/// `object()` and `has_key()`, under `object-function`, as OpenSCAD
/// 2026.10.31 gives them (checked by running it). Unlike the older
/// built-ins, `object()` reads its arguments' names, so both take every
/// argument in the order written. Each failure warns in OpenSCAD's words
/// and gives `undef`; `object()` stops at its first.
nonisolated enum ObjectFunctions {

    /// One argument as written: its name, if given, and value.
    struct Argument {
        let name: String?
        let value: Value
    }

    static let objectName = "object"
    static let hasKeyName = "has_key"
    static let names: Set<String> = [objectName, hasKeyName]

    /// What every message about an unnamed list's entry ends with.
    private static let entryRule = "In an unnamed list, entries must be [key,value] to set or [key] to delete. "
        + "The key must be <string>."

    static func call(_ name: String, _ arguments: [Argument], warn: @escaping Warn) -> Value {
        if name == hasKeyName {
            return hasKey(BuiltinCall(name: name, arguments: arguments.map(\.value), warn: warn))
        }
        return object(arguments, warn: warn)
    }

    /// `has_key(object, name)`: whether `object` has a member `name`, one
    /// whose value is `undef` among them. It stops at the first argument
    /// it can't take.
    static func hasKey(_ call: BuiltinCall) -> Value {
        guard call.expect(2), let object = call.object(0), let key = call.string(1) else { return .undef }
        return .bool(object[key] != nil)
    }

    /// `object(…)`: a named argument sets its member; an unnamed one is an
    /// object, whose members are each set, or a list of `[key, value]`
    /// entries to set and `[key]` entries to remove.
    static func object(_ arguments: [Argument], warn: Warn) -> Value {
        var builder = ObjectValue.Builder()
        for (index, argument) in arguments.enumerated() {
            if let name = argument.name {
                builder.set(name, argument.value)
                continue
            }
            switch argument.value {
            case .object(let object):
                builder.set(object)
            case .vector(let entries):
                for (element, entry) in entries.enumerated() {
                    if let message = apply(entry, to: &builder, argument: index, element: element) {
                        warn(message)
                        return .undef
                    }
                }
            default:
                let type = "<\(argument.value.typeName)>"
                // OpenSCAD's message ends in a space: its detail is empty here.
                warn("object(Argument \(index) \(type)) An unnamed argument must be either <object> or <list>, "
                     + "it is \(type). ")
                return .undef
            }
        }
        return .object(builder.object)
    }

    /// Applies one `[key, value]` or `[key]` entry; for one it can't,
    /// OpenSCAD's message, spaced as OpenSCAD spaces it.
    private static func apply(_ entry: Value, to builder: inout ObjectValue.Builder,
                              argument: Int, element: Int) -> String? {
        let place = "Argument \(argument) [Element \(element)"
        guard case .vector(let parts) = entry else {
            let type = "<\(entry.typeName)>"
            return "object( \(place) \(type)] ) Entry type is not a list, it is \(type). \(entryRule)"
        }
        guard let key = parts.first else {
            return "object(\(place) []]) Entry is empty. \(entryRule)"
        }
        guard parts.count <= 2 else {
            return "object(\(place) [...]]) Entry length is \(parts.count), must be 1 [key] or 2 [key,value]. \(entryRule)"
        }
        guard case .string(let name) = key else {
            let type = "<\(key.typeName)>"
            let shape = parts.count == 1 ? "[\(type)]" : "[\(type),value]"
            return "object(\(place) \(shape)]) The key of the entry is not <string> but \(type). \(entryRule)"
        }
        if let value = parts[safe: 1] {
            builder.set(name, value)
        } else {
            builder.remove(name)
        }
        return nil
    }
}
