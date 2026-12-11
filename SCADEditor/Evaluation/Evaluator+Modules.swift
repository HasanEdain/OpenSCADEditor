import Foundation

/// Module calls: a module defined in the file, `children()`, the built-in
/// modules, and names that are none of these.
nonisolated extension Evaluator {

    func instantiate(_ call: SyntaxNode, in frame: EvaluationFrame) throws {
        guard let callee = call.significantTokens.first, let use = use(at: callee) else { return }
        let arguments = call.nodes.first { $0.kind == .argumentList }
        let child = child(of: call)
        if case .binding(let range) = use.resolution, let module = try module(for: range, in: frame) {
            try invoke(module, named: use.name, arguments, child: child, from: frame, at: call.range)
        } else if use.name == BuiltinNames.childrenModule {
            try runChildren(arguments, in: frame, at: call.range)
        } else if use.name == BuiltinNames.loopModule {
            let bindings = arguments?.nodes.filter { $0.kind == .argument } ?? []
            try loop(bindings[...], child: child, in: frame)
        } else if ExperimentalBuiltins.isModule(use.name, enabling: features) {
            let parameters = BuiltinModuleParameters.modules[use.name]
            let binding = if let parameters {
                try bound(arguments, to: parameters, in: frame, at: call.range)
            } else {
                // One whose arguments OpenSCAD doesn't check: each `$` one is passed on.
                ArgumentBinding(try orderedArguments(arguments, in: frame), parameters: [])
            }
            // A built-in, and its children, run with the `$` variables it was passed.
            let inner = EvaluationFrame(parent: frame)
            for argument in binding.specials {
                guard let name = argument.name else { continue }
                inner.setSpecial(argument.value, name: name)
            }
            if let parameters {
                let value = { (name: String) in parameters.firstIndex(of: name).flatMap(binding.value(at:)) ?? .undef }
                let messages = ModuleValueWarnings.messages(module: use.name, value: value) { special($0, in: inner) }
                for message in messages { warn(message, at: call.range) }
            }
            if use.name == ExperimentalBuiltins.roofName {
                warnAboutRoofMethod(binding.value(at: 0) ?? .undef, at: call.range)
            }
            try runChild(child, in: inner)
        } else {
            // An unknown module: OpenSCAD warns each time, and neither
            // evaluates its arguments nor runs its children.
            warnIfUnknown(callee)
        }
    }

    /// A user-defined module: its parameters bound as a function's are, its
    /// `$children` and `$parent_modules` set, and its body run.
    private func invoke(_ module: ModuleValue, named name: String, _ arguments: SyntaxNode?,
                        child: SyntaxNode?, from caller: EvaluationFrame, at range: SourceRange) throws {
        guard callDepth < Self.maximumCallDepth else {
            throw EvaluationError(message: EvaluationError.moduleRecursion(name), range: range)
        }
        callDepth += 1
        moduleStack.append(name)
        defer {
            callDepth -= 1
            moduleStack.removeLast()
        }
        let statements = child.map { expanded($0.kind == .block ? $0.nodes : [$0]) } ?? []
        let invocation = ModuleInvocation(name: name, statements: statements, callSite: caller)
        let frame = try bind(module.parameters, definedIn: module.frame, in: module.source, includes: module.includes,
                             arguments, from: caller, invocation: invocation, at: range)
        frame.setSpecial(.number(Double(invocation.instantiations.count)), name: BuiltinNames.childrenVariable)
        frame.setSpecial(.number(Double(moduleStack.count)), name: BuiltinNames.parentModulesVariable)
        try inSource(module.source, includes: module.includes) { try runChild(module.body, in: frame) }
    }

    /// `children()`, `children(i)`, `children([i, j])`, `children([a : b])`:
    /// the call's children, each index's integer part; any other argument,
    /// or an index outside them, runs nothing for it, with OpenSCAD's message. They run where they
    /// were written, with this module's `$` variables, and with whichever
    /// of their scope's assignments they need. Its arguments are checked
    /// even outside a module, as OpenSCAD checks them.
    private func runChildren(_ arguments: SyntaxNode?, in frame: EvaluationFrame, at range: SourceRange) throws {
        let binding = try bound(arguments, to: BuiltinModuleParameters.children, in: frame, at: range)
        guard let invocation = frame.enclosingInvocation else { return }
        let children = invocation.instantiations
        let selected: [Value]
        switch binding.value(at: 0) {
        case nil: selected = children.indices.map { .number(Double($0)) }
        case .number(let index)?: selected = [.number(index)]
        case .vector(let indices)?: selected = indices
        case .range(let range)?: selected = range.values?.map(Value.number) ?? []
        case let other?:
            warn("Bad parameter type (\(other.echoed)) for children, only accept: empty, number, vector, range", at: range)
            return
        }
        let selection = selected.compactMap { $0.number.flatMap(Value.integer).flatMap { Int(exactly: $0) } }
        let scope = EvaluationFrame(parent: invocation.callSite, caller: frame)
        try enter(invocation.statements, in: scope)
        for index in selection {
            guard let statement = children[safe: index] else {
                warn("Children index (\(index)) out of bounds (\(children.count) children)", at: range)
                continue
            }
            try inSource(statement) { try run(statement.node, in: scope) }
        }
    }
}
