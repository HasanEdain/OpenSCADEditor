import Foundation

/// A call's arguments matched to a module's or function's parameters as
/// OpenSCAD 2026.10.31 matches them (checked by running it), in the order
/// written. An unnamed argument takes the next parameter not already named,
/// so `m(a = 1, 2)` sets `b` to 2; past the last parameter it is dropped,
/// with one `Too many unnamed arguments supplied` for the call. A named
/// argument sets its parameter, the last of a repeated name winning, and is
/// warned of as `supplied more than once` if its name came before, else as
/// `not specified as parameter` if no parameter has it (a `$` name excepted,
/// passed on to the callee instead), else as `overrides positional argument`
/// if an unnamed one already set it. Each warning comes where its argument
/// is, so they follow the order the arguments were written in.
nonisolated struct ArgumentBinding {

    static let tooMany = "Too many unnamed arguments supplied"

    let arguments: [ObjectFunctions.Argument]
    /// For each parameter, the index in `arguments` of the one that sets it.
    let sources: [Int?]
    /// The named `$` arguments that set no parameter, in order.
    let specials: [ObjectFunctions.Argument]
    let warnings: [String]

    init(_ arguments: [ObjectFunctions.Argument], parameters: [String]) {
        var sources = [Int?](repeating: nil, count: parameters.count)
        var specials: [ObjectFunctions.Argument] = []
        var warnings: [String] = []
        var named: Set<String> = []
        var setByPosition: Set<Int> = []
        var next = 0
        for (index, argument) in arguments.enumerated() {
            guard let name = argument.name else {
                while let parameter = parameters[safe: next], named.contains(parameter) { next += 1 }
                guard next < parameters.count else {
                    if !warnings.contains(Self.tooMany) { warnings.append(Self.tooMany) }
                    continue
                }
                sources[next] = index
                setByPosition.insert(next)
                next += 1
                continue
            }
            let position = parameters.firstIndex(of: name)
            if named.contains(name) {
                warnings.append("argument \"\(name)\" supplied more than once")
            } else if position == nil, !name.hasPrefix("$") {
                warnings.append("variable \"\(name)\" not specified as parameter")
            } else if let position, setByPosition.contains(position) {
                warnings.append("argument \"\(name)\" overrides positional argument")
            }
            named.insert(name)
            if let position {
                sources[position] = index
            } else if name.hasPrefix("$") {
                specials.append(argument)
            }
        }
        self.arguments = arguments
        self.sources = sources
        self.specials = specials
        self.warnings = warnings
    }

    /// The value set for the parameter at `position`; `nil` when no argument sets it.
    func value(at position: Int) -> Value? {
        sources[safe: position].flatMap { $0 }.flatMap { arguments[safe: $0]?.value }
    }
}
