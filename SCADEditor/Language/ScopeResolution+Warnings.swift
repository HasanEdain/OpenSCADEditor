import Foundation

/// The warnings and deprecations OpenSCAD 2026.10.31 gives about names, on
/// the lines it gives them (checked by running it; see ARCHITECTURE → Scope).
///
/// OpenSCAD finds overwrites and digit names when it reads the file, so in
/// all code. It finds unknown names only in code it runs; the editor reports
/// them in all code, which is a deliberate difference.
nonisolated extension ScopeResolution {

    func warnings(in tree: SyntaxTree) -> [Diagnostic] {
        let source = tree.source
        func diagnostic(_ message: String, at range: SourceRange,
                        _ severity: Diagnostic.Severity) -> Diagnostic? {
            source.position(of: range.start).map {
                Diagnostic(message: message, file: source.file, range: range, line: $0.line, severity: severity)
            }
        }
        var found = overwrites(in: source).compactMap { diagnostic($0.message, at: $0.range, .warning) }
        found += unknownUses(in: tree).compactMap { diagnostic(Self.unknownMessage($0), at: $0.range, .warning) }
        found += digitNames().compactMap { diagnostic(Diagnostic.digitName($0.name), at: $0.range, .deprecated) }
        return found.sorted { $0.range.start < $1.range.start }
    }

    /// Each later assignment in a scope, citing the line of the first.
    private func overwrites(in source: SourceText) -> [(message: String, range: SourceRange)] {
        assignmentGroups.values.flatMap { group -> [(message: String, range: SourceRange)] in
            guard let first = group.first, let firstLine = source.position(of: first.range.start)?.line,
                  let name = binding(at: first)?.name else { return [] }
            return group.dropFirst().map { (Diagnostic.overwritten(name, firstLine: firstLine), $0.range) }
        }
    }

    /// Unresolved uses that aren't built in. A `use` may supply functions and
    /// modules, and an `include` anything, so with one in the file those
    /// names may be defined elsewhere and aren't reported.
    private func unknownUses(in tree: SyntaxTree) -> [NameUse] {
        let statements = tree.root.nodes.map(\.kind)
        let includes = statements.contains(.includeStatement)
        let usesLibrary = statements.contains(.useStatement)
        let tested = Self.isUndefArguments(tree.root, resolution: self)
        return uses.filter { use in
            guard use.resolution == .unresolved, !tested.contains(use.range), !includes else { return false }
            switch use.namespace {
            case .variable: return !BuiltinNames.specialVariables.contains(use.name)
            case .function: return !usesLibrary && !BuiltinNames.functions.contains(use.name)
            case .module: return !usesLibrary && !BuiltinNames.modules.contains(use.name)
            }
        }
    }

    /// Names given directly to the built-in `is_undef`, which tests them
    /// without a warning.
    private static func isUndefArguments(_ node: SyntaxNode, resolution: ScopeResolution) -> Set<SourceRange> {
        var found: Set<SourceRange> = []
        if node.kind == .call, let callee = node.nodes.first, callee.kind == .name,
           let token = callee.significantTokens.first,
           resolution.uses.contains(where: { $0.range == token.range && $0.name == "is_undef"
                                             && $0.namespace == .function && $0.resolution == .unresolved }),
           let arguments = node.nodes.first(where: { $0.kind == .argumentList }) {
            for argument in arguments.nodes where argument.kind == .argument {
                if let value = argument.nodes.first, value.kind == .name,
                   let name = value.significantTokens.first {
                    found.insert(name.range)
                }
            }
        }
        for child in node.nodes { found.formUnion(isUndefArguments(child, resolution: resolution)) }
        return found
    }

    /// Every definition and use of a name that starts with a digit.
    private func digitNames() -> [(name: String, range: SourceRange)] {
        let defined = bindings.map { (name: $0.name, range: $0.nameRange) }
        let used = uses.map { (name: $0.name, range: $0.range) }
        return (defined + used).filter { $0.name.first?.isNumber ?? false }
    }

    private static func unknownMessage(_ use: NameUse) -> String {
        switch use.namespace {
        case .variable: Diagnostic.unknownVariable(use.name)
        case .function: Diagnostic.unknownFunction(use.name)
        case .module: Diagnostic.unknownModule(use.name)
        }
    }
}
