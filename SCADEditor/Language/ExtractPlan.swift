import Foundation

/// Extracting a selection (`ExtractSelection`) into a new top-level module
/// or function: the definition, inserted just before the top-level
/// statement holding the selection, and the call replacing it, passing by
/// name each variable the top level can't see. Proven as a rename is
/// (`ExtractPlan+Verify`): every use means what it meant, the moved ones
/// through their new parameters.
nonisolated struct ExtractPlan: Equatable, Sendable {

    /// A parameter of the new definition: the variable's own name, and its
    /// default when the variable is assigned literals only.
    struct Parameter: Equatable, Sendable {
        let name: String
        let defaultText: String?
        /// The variable it stands for, in the document.
        let variable: FileRange
    }

    /// Text put in place of a range of the document.
    struct Edit: Equatable, Sendable {
        let range: SourceRange
        let text: String
    }

    let kind: ExtractSelection.Kind
    let name: String
    let parameters: [Parameter]
    /// The definition inserted, then the call replacing the selection.
    let definition: Edit
    let call: Edit

    var edits: [Edit] { [definition, call] }

    /// The document's text with the extract made: the edits from the end
    /// back, so each lands on the text it was worked out for. The definition
    /// is inserted where a top-level selection starts, so at a tie the
    /// replacement, which ends later, goes first and the insertion lands before it.
    func applied(to source: SourceText) -> String {
        var bytes = source.bytes
        for edit in edits.sorted(by: { ($0.range.start, $0.range.end) > ($1.range.start, $1.range.end) }) {
            bytes.replaceSubrange(edit.range.start.utf8 ..< edit.range.end.utf8, with: Array(edit.text.utf8))
        }
        return String(decoding: bytes, as: UTF8.self)
    }

    /// The parameter list, each with its default: `(depth = 5, r)`.
    static func parameterList(_ parameters: [Parameter]) -> String {
        "(" + parameters.map { parameter in
            parameter.defaultText.map { "\(parameter.name) = \($0)" } ?? parameter.name
        }.joined(separator: ", ") + ")"
    }

    /// The call's arguments, each by name: `(depth = depth, r = r)`.
    static func argumentList(_ parameters: [Parameter]) -> String {
        "(" + parameters.map { "\($0.name) = \($0.name)" }.joined(separator: ", ") + ")"
    }

    /// The definition's text: a module whose body is the statements, a
    /// level in, or a function of the expression; a blank line after.
    static func definitionText(kind: ExtractSelection.Kind, name: String, parameters: [Parameter],
                               body: String) -> String {
        switch kind {
        case .statements:
            let indented = body.split(separator: "\n", omittingEmptySubsequences: false)
                .map { $0.isEmpty ? "" : bodyIndent + $0 }.joined(separator: "\n")
            return "module \(name)\(parameterList(parameters)) {\n\(indented)\n}\n\n"
        case .expression:
            return "function \(name)\(parameterList(parameters)) = \(body);\n\n"
        }
    }

    /// How far a module's body is indented.
    static let bodyIndent = "    "
}
