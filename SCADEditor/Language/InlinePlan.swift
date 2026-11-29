import Foundation

/// Inlining a variable: every use takes its value, parenthesized only where
/// precedence needs it, and its assignment goes, its line with it when
/// nothing else is on it. Proven as a rename is (`InlinePlan+Verify`): the
/// value's names mean what they meant at the assignment, everything else
/// what it meant, and each pasted value parses as one expression.
nonisolated struct InlinePlan: Equatable, Sendable {

    /// Text put in place of a range of the document.
    struct Edit: Equatable, Sendable {
        let range: SourceRange
        let text: String
    }

    let name: String
    /// The assignment's removal, then each use's replacement, in the document's order.
    let removal: Edit
    let replacements: [Edit]
    /// The value's own text, as written at the assignment.
    let value: String

    var edits: [Edit] { ([removal] + replacements).sorted { $0.range.start < $1.range.start } }

    /// The document's text with the inline made.
    func applied(to source: SourceText) -> String {
        var bytes = source.bytes
        for edit in edits.reversed() {
            bytes.replaceSubrange(edit.range.start.utf8 ..< edit.range.end.utf8, with: Array(edit.text.utf8))
        }
        return String(decoding: bytes, as: UTF8.self)
    }

    /// Where `offset` of the old text is in the inlined text, outside the edits.
    func moved(_ offset: SourceOffset) -> SourceOffset {
        let delta = edits.filter { $0.range.end <= offset }.reduce(0) { $0 + $1.text.utf8.count - $1.range.length }
        return SourceOffset(utf8: offset.utf8 + delta)
    }

    /// The inline of the variable whose assignment or use is at `offset` in the document.
    static func make(at offset: SourceOffset, in resolution: ScopeResolution, source: SourceText) -> Result<InlinePlan, InlineRefusal> {
        let document = resolution.file
        guard let tree = resolution.trees[document], let binding = variable(at: offset, in: resolution) else {
            return .failure(.notAVariable)
        }
        if binding.name.hasPrefix("$") { return .failure(.dollarVariable(binding.name)) }
        guard binding.kind == .assignment else { return .failure(.notAnAssignment(binding.name)) }
        if let group = resolution.assignmentGroups.values.first(where: { $0.contains(binding.location) }), group.count > 1 {
            return .failure(.reassigned(name: binding.name, lines: group.map { source.position(of: $0.range.start)?.line ?? 0 }))
        }
        let uses = resolution.uses.filter { $0.resolution == .binding(binding.location) }
        if let outside = uses.first(where: { $0.location.file != document }) {
            return .failure(.usedElsewhere(file: outside.location.file.path(from: document)))
        }
        guard let statement = assignment(at: binding, in: tree), let value = statement.nodes.last else { return .failure(.notAVariable) }
        var effects = false
        value.walk { if $0.kind == .echoExpression || $0.kind == .assertExpression { effects = true } }
        if effects { return .failure(.hasSideEffects(binding.name)) }
        let text = String(decoding: source.bytes[value.range.start.utf8 ..< value.range.end.utf8], as: UTF8.self)
        let tight = tightness(of: value)
        let replacements = uses.sorted { $0.range.start < $1.range.start }.map { use in
            let parenthesized = tight < needed(at: use.range, in: parent(of: use.range, in: tree.root))
            return Edit(range: use.range, text: parenthesized ? "(" + text + ")" : text)
        }
        let plan = InlinePlan(name: binding.name, removal: Edit(range: removalRange(of: statement, in: source), text: ""),
                              replacements: replacements, value: text)
        if let changed = plan.firstChangedMeaning(in: resolution, source: source, value: value, uses: uses,
                                                  statement: statement.range) {
            return .failure(changed)
        }
        return .success(plan)
    }

    /// The variable defined at `offset`, or meant by a use there.
    private static func variable(at offset: SourceOffset, in resolution: ScopeResolution) -> Binding? {
        let document = resolution.file
        if let defined = resolution.bindings.first(where: {
            $0.location.file == document && $0.namespace == .variable && $0.nameRange.start <= offset && offset <= $0.nameRange.end
        }) {
            return defined
        }
        guard let use = resolution.uses.first(where: {
            $0.location.file == document && $0.namespace == .variable && $0.range.start <= offset && offset <= $0.range.end
        }), case .binding(let to) = use.resolution else { return nil }
        return resolution.binding(at: to)
    }

    /// The assignment statement whose name is `binding`'s.
    private static func assignment(at binding: Binding, in tree: SyntaxTree) -> SyntaxNode? {
        var found: SyntaxNode?
        tree.root.walk { node in
            if node.kind == .assignment, node.range.start == binding.nameRange.start { found = node }
        }
        return found
    }

    /// The statement's range, widened to its whole line, return included,
    /// when nothing but spaces shares the line.
    private static func removalRange(of statement: SyntaxNode, in source: SourceText) -> SourceRange {
        let bytes = source.bytes
        let space: Set<UInt8> = [UInt8(ascii: " "), UInt8(ascii: "\t")]
        var start = statement.range.start.utf8, end = statement.range.end.utf8
        while start > 0, space.contains(bytes[start - 1]) { start -= 1 }
        while end < bytes.count, space.contains(bytes[end]) { end += 1 }
        let alone = (start == 0 || bytes[start - 1] == UInt8(ascii: "\n"))
            && (end == bytes.count || bytes[end] == UInt8(ascii: "\n"))
        guard alone else { return statement.range }
        if end < bytes.count { end += 1 }
        return SourceRange(start: SourceOffset(utf8: start), end: SourceOffset(utf8: end)) ?? statement.range
    }
}
