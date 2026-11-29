import Foundation

/// The document's scopes, kept from scope resolution so an editor can ask
/// which names are visible at a place: each scope's text and definitions,
/// and each assignment's value with its order rule. A use written at that
/// place would resolve to exactly the definition `names(at:)` gives for it,
/// as the resolver would resolve it (ARCHITECTURE → Scope).
nonisolated struct VisibleScopes: Sendable {

    /// One scope, as the resolver left it.
    struct Region: Sendable {
        let range: SourceRange
        /// The scope around it, by index; `nil` for the file's own.
        let parent: Int?
        let isCallScope: Bool
        let clearsCutoff: Bool
        let seesWholeParent: Bool
        let variables: [String: Variable]
        /// Its own functions and modules, then those from `use`d files, which its own win over.
        let functions: [String: FileRange]
        let modules: [String: FileRange]
        let usedFunctions: [String: FileRange]
        let usedModules: [String: FileRange]
    }

    struct Variable: Sendable {
        let binding: FileRange
        let firstIndex: Int
        let visibleFrom: SourceOffset?
    }

    /// An assignment's value: in it, a variable of `region` is seen only if
    /// its first assignment comes before position `index`.
    struct Cutoff: Sendable {
        let range: SourceRange
        let region: Int
        let index: Int
    }

    let regions: [Region]
    let cutoffs: [Cutoff]

    /// The scopes of `file` among `frames` (the resolver's, in the order made)
    /// and the cutoffs in it.
    init(file: SourceFileID, frames: [ScopeFrame], cutoffs: [(file: SourceFileID, range: SourceRange,
                                                                cutoff: ScopeResolver.Cutoff)]) {
        let kept = frames.filter { $0.file == file && $0.range != nil }
        let index = Dictionary(kept.enumerated().map { (ObjectIdentifier($1), $0) }) { first, _ in first }
        regions = kept.compactMap { frame in
            guard let range = frame.range else { return nil }
            return Region(range: range, parent: frame.parent.flatMap { index[ObjectIdentifier($0)] },
                          isCallScope: frame.isCallScope, clearsCutoff: frame.clearsCutoff,
                          seesWholeParent: frame.seesWholeParent,
                          variables: frame.variables.mapValues {
                              Variable(binding: $0.binding, firstIndex: $0.firstIndex, visibleFrom: $0.visibleFrom)
                          },
                          functions: frame.functions, modules: frame.modules,
                          usedFunctions: frame.usedFunctions, usedModules: frame.usedModules)
        }
        self.cutoffs = cutoffs.compactMap { entry in
            guard entry.file == file, let region = index[ObjectIdentifier(entry.cutoff.frame)] else { return nil }
            return Cutoff(range: entry.range, region: region, index: entry.cutoff.index)
        }
    }

    /// Every name visible at `offset`, each meaning the definition a use
    /// written there would resolve to: inner scopes shadow outer ones in
    /// each namespace, a scope's own functions and modules win over used
    /// ones, a `let` or loop variable is seen after its own argument, an
    /// assignment's value sees only the variables assigned before it, and a
    /// `$` variable is seen only up to the nearest call's scope. From
    /// `region` (by index) instead of the innermost holding `offset`: what a
    /// use there would mean without the scopes inside `region`.
    func names(at offset: SourceOffset, from region: Int? = nil) -> [VisibleName] {
        guard var current = region ?? innermost(holding: offset), regions.indices.contains(current) else { return [] }
        let cutoff = innermostCutoff(holding: offset)
        var seen: [Namespace: Set<String>] = [:]
        var names: [VisibleName] = []
        func add(_ name: String, _ namespace: Namespace, _ binding: FileRange) {
            guard seen[namespace, default: []].insert(name).inserted else { return }
            names.append(VisibleName(name: name, namespace: namespace, binding: binding))
        }
        var pastCall = false, pastLiteral = false, seesWhole = false
        while true {
            let region = regions[current]
            for (name, variable) in region.variables where Self.sees(name, variable, in: current, at: offset, cutoff: cutoff,
                                                                     pastCall: pastCall, pastLiteral: pastLiteral,
                                                                     seesWhole: seesWhole) {
                add(name, .variable, variable.binding)
            }
            for (name, binding) in region.functions { add(name, .function, binding) }
            for (name, binding) in region.usedFunctions { add(name, .function, binding) }
            for (name, binding) in region.modules { add(name, .module, binding) }
            for (name, binding) in region.usedModules { add(name, .module, binding) }
            pastCall = pastCall || region.isCallScope
            pastLiteral = pastLiteral || region.clearsCutoff
            seesWhole = region.seesWholeParent
            guard let parent = region.parent else { break }
            current = parent
        }
        return names
    }

    /// The variable `name` means at `offset`, looked for from `region` out,
    /// by the rules `names(at:from:)` uses; `nil` if none is visible. One
    /// name, without listing the rest: a file's every inner variable asks
    /// this once (`ScopeResolution.shadows()`).
    func variable(named name: String, at offset: SourceOffset, from region: Int) -> FileRange? {
        guard regions.indices.contains(region) else { return nil }
        let cutoff = innermostCutoff(holding: offset)
        var current = region
        var pastCall = false, pastLiteral = false, seesWhole = false
        while true {
            let scope = regions[current]
            if let variable = scope.variables[name],
               Self.sees(name, variable, in: current, at: offset, cutoff: cutoff,
                         pastCall: pastCall, pastLiteral: pastLiteral, seesWhole: seesWhole) {
                return variable.binding
            }
            pastCall = pastCall || scope.isCallScope
            pastLiteral = pastLiteral || scope.clearsCutoff
            seesWhole = scope.seesWholeParent
            guard let parent = scope.parent else { return nil }
            current = parent
        }
    }

    /// Whether `variable`, named `name` in the scope at index `region`, is
    /// seen at `offset`: a `$` variable only up to the nearest call's scope,
    /// an assignment's value only the variables assigned before it, and a
    /// `let` or loop variable only after its own argument.
    private static func sees(_ name: String, _ variable: Variable, in region: Int, at offset: SourceOffset,
                             cutoff: Cutoff?, pastCall: Bool, pastLiteral: Bool, seesWhole: Bool) -> Bool {
        if name.hasPrefix("$"), pastCall { return false }
        if let cutoff, cutoff.region == region, !pastLiteral, variable.firstIndex >= cutoff.index { return false }
        if let from = variable.visibleFrom, from > offset, !seesWhole { return false }
        return true
    }

    /// The smallest scope holding `offset`; of equal ones, the inner, made
    /// later. A scope holds its text up to, not including, its end, so a
    /// statement written right after another is outside it; the file's own
    /// holds its end too. Ask at the start of a name being typed.
    private func innermost(holding offset: SourceOffset) -> Int? {
        regions.indices.filter { holds(regions[$0].range, offset) || (regions[$0].parent == nil && offset == regions[$0].range.end) }
            .min { (regions[$0].range.length, -$0) < (regions[$1].range.length, -$1) }
    }

    private func innermostCutoff(holding offset: SourceOffset) -> Cutoff? {
        cutoffs.filter { holds($0.range, offset) }.min { $0.range.length < $1.range.length }
    }

    private func holds(_ range: SourceRange, _ offset: SourceOffset) -> Bool {
        range.start <= offset && offset < range.end
    }
}
