import Foundation
@testable import SCADEditor

/// Evaluates small programs for the evaluator's tests.
enum Evaluate {

    /// The value of `expression`, evaluated as `v = expression;` after
    /// `prelude`'s definitions.
    static func value(_ expression: String, after prelude: String = "") -> Value? {
        let text = prelude + "\nv = " + expression + ";\n"
        let source = SourceText(text)
        let tree = Parser.parse(source)
        let evaluator = Evaluator(tree, resolution: ScopeResolution(tree), preview: true)
        guard evaluator.run() == nil else { return nil }
        let name = tree.root.nodes.last { $0.kind == .assignment }?.significantTokens.first
        return name.flatMap { evaluator.root.value(for: evaluator.at($0)) }
    }

    /// `expression`'s value as `echo` writes it.
    static func echoed(_ expression: String, after prelude: String = "") -> String? {
        value(expression, after: prelude)?.echoed
    }

    /// The diagnostics from evaluating `text`, as `line: message`,
    /// following the experimental `features`.
    static func diagnostics(_ text: String, features: Set<String> = []) async -> [String] {
        await Evaluation.run(Parser.parse(SourceText(text)), features: features).diagnostics
            .map { "\($0.line): \($0.message)" }
    }

    /// The errors only, for tests about what stops evaluation.
    static func errors(_ text: String) async -> [String] {
        await Evaluation.run(Parser.parse(SourceText(text))).diagnostics
            .filter { $0.severity == .error }.map { "\($0.line): \($0.message)" }
    }
}
