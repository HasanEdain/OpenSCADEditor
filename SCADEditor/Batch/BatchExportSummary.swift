import SwiftUI

/// A batch's progress in a line: how many files are written, and how many
/// failed or were stopped.
struct BatchExportSummary: View {

    let total: Int
    let written: Int
    let failed: Int
    let stopped: Int
    let isRunning: Bool

    init(total: Int, written: Int, failed: Int = 0, stopped: Int = 0, isRunning: Bool) {
        self.total = total
        self.written = written
        self.failed = failed
        self.stopped = stopped
        self.isRunning = isRunning
    }

    /// `run`'s progress.
    init(run: BatchExportRun) {
        self.init(total: run.files.count, written: run.count(.written), failed: run.failedCount,
                  stopped: run.count(.stopped), isRunning: run.isRunning)
    }

    var body: some View {
        Text(text).foregroundStyle(.secondary)
    }

    var text: String {
        var parts = ["\(written) of \(total) written"]
        if failed > 0 { parts.append("\(failed) failed") }
        if stopped > 0 { parts.append("\(stopped) stopped") }
        return (isRunning ? "Rendering: " : "") + parts.joined(separator: ", ")
    }
}

#Preview("Running") {
    BatchExportSummary(total: 8, written: 3, failed: 1, isRunning: true).padding()
}

#Preview("All written") {
    BatchExportSummary(total: 8, written: 8, isRunning: false).padding()
}

#Preview("Stopped with a failure") {
    BatchExportSummary(total: 8, written: 3, failed: 1, stopped: 4, isRunning: false).padding()
}
