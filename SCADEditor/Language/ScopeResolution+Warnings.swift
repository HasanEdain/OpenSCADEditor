import Foundation

/// The warnings and deprecations OpenSCAD 2026.10.31 gives about names and
/// the files a document uses and includes, on the lines it gives them
/// (checked by running it; see ARCHITECTURE → Scope). A message about
/// another file names that file.
///
/// OpenSCAD finds overwrites, digit names and missing files when it reads a
/// file, so in all code of every file. It finds unknown names only in code
/// it runs; the editor reports them in all code of the document's own file,
/// a deliberate difference, and in no other file: a library's code that
/// never runs isn't the user's to fix (BOSL2 has some).
nonisolated extension ScopeResolution {

    func warnings() -> [Diagnostic] {
        var found = overwrites().compactMap { diagnostic($0.message, at: $0.location, .warning) }
        found += missingFiles().compactMap { diagnostic($0.message, at: $0.location, .warning) }
        found += unknownUses().flatMap { use in
            unknownMessages(use).compactMap { diagnostic($0, at: use.location, .warning) }
        }
        found += digitNames().compactMap { diagnostic(Diagnostic.digitName($0.name), at: $0.location, .deprecated) }
        return found.uniqued().sorted(by: inReadingOrder)
    }

    private func diagnostic(_ message: String, at location: FileRange,
                            _ severity: Diagnostic.Severity) -> Diagnostic? {
        trees[location.file]?.source.position(of: location.range.start).map {
            Diagnostic(message: message, file: location.file, range: location.range, line: $0.line, severity: severity)
        }
    }

    /// The document's messages first, then each other file's by path, each
    /// file's in order.
    private func inReadingOrder(_ a: Diagnostic, _ b: Diagnostic) -> Bool {
        guard a.file == b.file else {
            if a.file == file || b.file == file { return a.file == file }
            return (a.file.path ?? "") < (b.file.path ?? "")
        }
        return a.range.start < b.range.start
    }

    /// Each later assignment in a scope, citing the first. Across files,
    /// OpenSCAD reports one only when the first is in the document or in the
    /// overwrite's own file, and names the first's file unless both are in
    /// the document. A file included twice assigns at the same place twice,
    /// which is no overwrite.
    private func overwrites() -> [(message: String, location: FileRange)] {
        assignmentGroups.values.flatMap { group -> [(message: String, location: FileRange)] in
            guard let first = group.first,
                  let firstLine = trees[first.file]?.source.position(of: first.range.start)?.line,
                  let name = binding(at: first)?.name else { return [] }
            return group.dropFirst().compactMap { later in
                guard later != first, first.file == file || first.file == later.file else { return nil }
                let named = first.file == file && later.file == file ? nil : first.file.path(from: file)
                return (Diagnostic.overwritten(name, firstLine: firstLine, inFile: named), later)
            }
        }
    }

    /// A `use` or `include` whose file isn't found, or is refused.
    private func missingFiles() -> [(message: String, location: FileRange)] {
        references.compactMap { reference in
            switch (reference.kind, reference.status) {
            case (.use, .missing): (Diagnostic.cantOpenLibrary(reference.name), reference.location)
            case (.include, .missing), (.include, .refused): (Diagnostic.cantFindInclude(reference.name), reference.location)
            default: nil
            }
        }
    }

    /// For each use whose name OpenSCAD calls unknown each time the code
    /// holding it runs, with nothing giving it a value, that warning: the
    /// static warnings' unknown names, and the document's `$` variables
    /// (which callers may set, so only running the code can tell). The
    /// evaluator gives the warning each time, so a loop's count matches
    /// OpenSCAD's (`evaluation-repeats`).
    func runtimeUnknowns() -> [FileRange: [String]] {
        Dictionary(unknownUses(includingDynamic: true).map { ($0.location, unknownMessages($0)) },
                   uniquingKeysWith: { first, _ in first })
    }

    /// The document's own unresolved uses that aren't built in, and with
    /// `includingDynamic` its `$` variables too. A file that couldn't be
    /// read may define any name it could supply: an `include` anything, a
    /// `use` functions and modules. Those aren't reported.
    private func unknownUses(includingDynamic: Bool = false) -> [NameUse] {
        let unread = references.filter(\.status.isUnread).map(\.kind)
        let includesUnread = unread.contains(.include)
        let usesUnread = unread.contains(.use)
        let builtinCalls = Set(uses.filter { $0.name == "is_undef" && $0.namespace == .function
                                             && $0.resolution == .unresolved }.map(\.location))
        let tested = trees.values.reduce(into: Set<FileRange>()) {
            $0.formUnion(Self.isUndefArguments(in: $1, builtinCalls: builtinCalls))
        }
        return uses.filter { use in
            guard use.location.file == file, !tested.contains(use.location), !includesUnread else { return false }
            if use.resolution == .dynamic { return includingDynamic && use.namespace == .variable }
            guard use.resolution == .unresolved else { return false }
            switch use.namespace {
            case .variable: return !BuiltinNames.specialVariables.contains(use.name) && BuiltinNames.constants[use.name] == nil
            case .function: return !usesUnread && !ExperimentalBuiltins.isFunction(use.name, enabling: features)
            case .module: return !usesUnread && !ExperimentalBuiltins.isModule(use.name, enabling: features)
            }
        }
    }

    /// Names given directly to the built-in `is_undef` (its calls at
    /// `builtinCalls`), which tests them without a warning.
    private static func isUndefArguments(in tree: SyntaxTree, builtinCalls: Set<FileRange>) -> Set<FileRange> {
        let file = tree.source.file
        func arguments(_ node: SyntaxNode) -> Set<FileRange> {
            var found: Set<FileRange> = []
            if node.kind == .call, let callee = node.nodes.first, callee.kind == .name,
               let token = callee.significantTokens.first,
               builtinCalls.contains(FileRange(file: file, range: token.range)),
               let list = node.nodes.first(where: { $0.kind == .argumentList }) {
                for argument in list.nodes where argument.kind == .argument {
                    if let value = argument.nodes.first, value.kind == .name,
                       let name = value.significantTokens.first {
                        found.insert(FileRange(file: file, range: name.range))
                    }
                }
            }
            for child in node.nodes { found.formUnion(arguments(child)) }
            return found
        }
        return arguments(tree.root)
    }

    /// Every definition and use of a name that starts with a digit.
    private func digitNames() -> [(name: String, location: FileRange)] {
        let defined = bindings.map { (name: $0.name, location: $0.location) }
        let used = uses.map { (name: $0.name, location: $0.location) }
        return (defined + used).filter { $0.name.first?.isNumber ?? false }
    }

    /// What OpenSCAD says of an unknown use, in its order: a gated
    /// built-in's feature not being enabled comes first.
    private func unknownMessages(_ use: NameUse) -> [String] {
        switch use.namespace {
        case .variable: [Diagnostic.unknownVariable(use.name)]
        case .module:
            ExperimentalBuiltins.isDisabledModule(use.name, enabling: features)
                ? [Diagnostic.experimentalNotEnabled("module", use.name), Diagnostic.unknownModule(use.name)]
                : [Diagnostic.unknownModule(use.name)]
        case .function:
            ExperimentalBuiltins.isDisabledFunction(use.name, enabling: features)
                ? [Diagnostic.experimentalNotEnabled("function", use.name), Diagnostic.unknownFunction(use.name)]
                : [Diagnostic.unknownFunction(use.name)]
        }
    }
}
