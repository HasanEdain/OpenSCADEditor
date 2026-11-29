import Testing

/// The suites that drive a find bar, nested here so they run one after
/// another. A find bar searches for what the find pasteboard holds, and that
/// pasteboard is one for the whole process: run side by side, one suite's
/// search string replaced another's mid-test, and Find Next found nothing
/// (`FindInFoldsTests` failed in a full run only).
@MainActor
@Suite("Find pasteboard — the suites that share it, one at a time", .serialized)
enum FindPasteboardSuites {}
