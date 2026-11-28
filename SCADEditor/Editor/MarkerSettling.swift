import Foundation

/// Which markers show while a statement is being typed. A closed statement
/// (`SyntaxNode.isClosed`) shows each analysis's messages as soon as they
/// land, so a fixed error goes at once. The statement being typed (the
/// innermost one holding both the caret and the last edit), while it isn't
/// closed, shows nothing new: its messages stay as they were until it is
/// closed or the caret leaves it. One merely holding the caret (a file just
/// opened, a click into it) isn't being typed, and shows its messages. While its syntax
/// errors are the file's only ones, evaluation can't run, so what the last
/// evaluation showed (echoes and its messages) stays too. Plain logic.
nonisolated enum MarkerSettling {

    /// What an analysis tells the rule beyond its markers, in UTF-16 offsets
    /// of the text analysed.
    struct Context: Sendable {
        /// Every statement not yet closed, at any depth.
        let openStatements: [NSRange]
        /// Where each syntax error's cause is.
        let syntaxCauses: [Int]

        static let none = Context(openStatements: [], syntaxCauses: [])
    }

    /// The markers to show: an analysis's `fresh` markers, settled against
    /// the caret and the last edit's end, with `shown` the markers on screen
    /// before it (moved with edits since).
    static func settle(_ fresh: [LineMarker], _ context: Context, caret: Int?, lastEdit: Int?,
                       shown: [LineMarker]) -> [LineMarker] {
        guard let caret, let lastEdit, let open = innermost(context.openStatements, holding: caret) else { return fresh }
        let inOpen = { (offset: Int) in open.location <= offset && offset <= NSMaxRange(open) }
        guard inOpen(lastEdit) else { return fresh }
        // Evaluation didn't run, and only because of the statement being typed.
        let keepsEvaluation = !context.syntaxCauses.isEmpty && context.syntaxCauses.allSatisfy(inOpen)
        return fresh.filter { !inOpen($0.cause) }
            + shown.filter { inOpen($0.location) || (keepsEvaluation && $0.stage == .evaluation) }
    }

    /// The smallest open statement holding `caret`, its end included: the
    /// caret just after what was typed is in it.
    private static func innermost(_ statements: [NSRange], holding caret: Int) -> NSRange? {
        statements.filter { $0.location <= caret && caret <= NSMaxRange($0) }.min { $0.length < $1.length }
    }
}
