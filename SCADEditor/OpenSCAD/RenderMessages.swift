import Foundation

/// The messages a render's OpenSCAD printed, as OpenSCAD 2026.10.31 writes
/// them: `ERROR:`, `WARNING:` or `DEPRECATED:`, the message, then
/// ` in file <name>, line <n>` when it has a place. Those about the document
/// (its copy's name) are kept by line; those with no place are kept apart,
/// for the status line; those about another file (a library) aren't kept,
/// and `TRACE:` lines aren't messages. The same message again at the same
/// place is counted, as the editor's own are.
nonisolated struct RenderMessages: Equatable, Sendable {

    /// One message, how many times it came, and its line (from 1) when it has one.
    struct Message: Equatable, Sendable {
        let severity: Diagnostic.Severity
        let text: String
        let line: Int?
        var count = 1
    }

    /// The document's messages with a line, in the order first printed.
    let lined: [Message]
    /// The messages with no place, in the order first printed.
    let unlined: [Message]

    static let none = RenderMessages(lined: [], unlined: [])

    private static let severities: [(prefix: String, severity: Diagnostic.Severity)] = [
        ("ERROR: ", .error), ("WARNING: ", .warning), ("DEPRECATED: ", .deprecated),
    ]
    private static let place = /^(.*) in file (.+), line (\d+)$/

    /// The messages in `output`, the document's copy named `document` (its
    /// folder already taken off, as `RenderJob.outcome` does).
    static func parse(_ output: String, document: String) -> RenderMessages {
        var lined: [Message] = [], unlined: [Message] = []
        for line in output.split(whereSeparator: \.isNewline) {
            guard let (prefix, severity) = severities.first(where: { line.hasPrefix($0.prefix) }) else { continue }
            let body = String(line.dropFirst(prefix.count))
            if let match = body.wholeMatch(of: place) {
                guard String(match.2) == document, let number = Int(match.3) else { continue }
                add(Message(severity: severity, text: String(match.1), line: number), to: &lined)
            } else {
                add(Message(severity: severity, text: body, line: nil), to: &unlined)
            }
        }
        return RenderMessages(lined: lined, unlined: unlined)
    }

    /// `message` added to `messages`, or counted on the one it repeats.
    private static func add(_ message: Message, to messages: inout [Message]) {
        if let at = messages.firstIndex(where: {
            $0.severity == message.severity && $0.text == message.text && $0.line == message.line
        }) {
            messages[at].count += 1
        } else {
            messages.append(message)
        }
    }

    /// What the status line adds after a render's outcome: `2 warnings`,
    /// `1 error, 3 warnings`; `nil` when there is none with no place.
    var unlinedSummary: String? {
        let parts: [(Diagnostic.Severity, String, String)] = [
            (.error, "error", "errors"), (.warning, "warning", "warnings"), (.deprecated, "deprecation", "deprecations"),
        ]
        let counted = parts.compactMap { severity, one, many -> String? in
            let count = unlined.filter { $0.severity == severity }.reduce(0) { $0 + $1.count }
            return count == 0 ? nil : "\(count) \(count == 1 ? one : many)"
        }
        return counted.isEmpty ? nil : counted.joined(separator: ", ")
    }
}
