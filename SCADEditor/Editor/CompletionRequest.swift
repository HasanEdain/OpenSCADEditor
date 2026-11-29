import Foundation

/// Why the completion list is to open: a pause in typing, which needs two
/// characters of a name, or ⌥Esc, which needs none.
nonisolated enum CompletionRequest: Sendable {
    case automatic, explicit
}
