import Foundation

/// What setting a parameter to a value replaces in the text now
/// (`customizer-edit`): its value's text where the file assigns it last, the
/// assignment OpenSCAD uses; in a vector, only the numbers that changed, so
/// the rest of its text stays as written. Read from the text at the moment
/// of the edit, since the analysis may lag the typing or a drag.
nonisolated enum CustomizerEdit {

    /// A range of the text (UTF-16) and what goes in its place.
    struct Replacement: Equatable, Sendable {
        let range: NSRange
        let text: String
    }

    /// The replacements setting `name` to `value` in `text`: none when it
    /// already holds it, `nil` when `text` has no such parameter.
    static func replacements(setting name: String, to value: CustomizerParameter.Value,
                             in text: String) -> [Replacement]? {
        let source = SourceText(text), tree = Parser.parse(source)
        guard let parameter = parameter(named: name, in: tree) else { return nil }
        guard parameter.initial != value else { return [] }
        if case .vector(let old) = parameter.initial, case .vector(let new) = value, old.count == new.count,
           let elements = elements(at: parameter.valueRange, in: tree), elements.count == old.count {
            return zip(elements, zip(old, new)).compactMap { element, pair in
                guard pair.0 != pair.1, let range = source.utf16Range(of: element.range) else { return nil }
                return Replacement(range: range, text: CustomizerValueText.text(of: pair.1))
            }
        }
        guard let range = source.utf16Range(of: parameter.valueRange) else { return nil }
        return [Replacement(range: range, text: CustomizerValueText.text(of: value))]
    }

    /// The value `name` holds in `text` now.
    static func value(of name: String, in text: String) -> CustomizerParameter.Value? {
        parameter(named: name, in: Parser.parse(SourceText(text)))?.initial
    }

    private static func parameter(named name: String, in tree: SyntaxTree) -> CustomizerParameter? {
        CustomizerReader.parameters(in: tree, evenWithErrors: true).first { $0.name == name }
    }

    /// The element nodes of the vector written at `range`.
    private static func elements(at range: SourceRange, in tree: SyntaxTree) -> [SyntaxNode]? {
        var found: [SyntaxNode]?
        tree.root.walk { node in
            if found == nil, node.kind == .vector, node.range == range { found = node.nodes }
        }
        return found
    }
}
